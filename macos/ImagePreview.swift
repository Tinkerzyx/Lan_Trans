import Foundation
import CoreGraphics
import ImageIO
import Darwin

struct ImageThumbnail {
    let image: CGImage
    let width: Int
    let height: Int
    var cost: Int { image.bytesPerRow * image.height }
}
enum ImagePreviewError: Error {
    case unavailable, type, size, dimensions, damaged, busy
    var message: String {
        switch self {
        case .unavailable: return "图片不可读取或已变化，请重新选择。"
        case .type: return "图片须为内容与扩展名一致的 PNG、JPEG、GIF 或 BMP。"
        case .size: return "图片须大于 0 字节且不超过 50 MiB。"
        case .dimensions: return "图片尺寸超过安全预览限制（边长 16384、总像素 4000 万）。"
        case .damaged: return "图片损坏或无法安全解码，未生成预览。"
        case .busy: return "图片预览繁忙，请稍后重试。"
        }
    }
}
protocol ImagePreviewClient: AnyObject {
    func request(_ url: URL, expectedName: String, completion: @escaping (Result<ImageThumbnail, ImagePreviewError>) -> Void)
    func cancelAll()
}

// The provider exposes bounded pread calls on an already opened regular file;
// it never materializes the original file as Data or opens a URL in ImageIO.
private final class PreviewFile {
    let fd: Int32
    let before: stat
    private let cancelled: () -> Bool
    private let deadline = ProcessInfo.processInfo.systemUptime + 5
    private let lock = NSLock()
    private var budget = 128 * 1024 * 1024
    init(_ url: URL, cancelled: @escaping () -> Bool) throws {
        guard url.isFileURL, url.host == nil || url.host == "" || url.host == "localhost", url.path.utf8.count <= 4096 else { throw ImagePreviewError.unavailable }
        let components = url.path.split(separator: "/", omittingEmptySubsequences: false)
        guard components.first == "", components.count > 1 else { throw ImagePreviewError.unavailable }
        var directory = Darwin.open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard directory >= 0 else { throw ImagePreviewError.unavailable }
        defer { Darwin.close(directory) }
        for item in components.dropFirst().dropLast() {
            guard !item.isEmpty, item != ".", item != ".." else { throw ImagePreviewError.unavailable }
            let next = String(item).withCString { openat(directory, $0, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) }
            guard next >= 0 else { throw ImagePreviewError.unavailable }
            Darwin.close(directory); directory = next
        }
        guard let name = components.last, !name.isEmpty, name != ".", name != ".." else { throw ImagePreviewError.unavailable }
        let file = String(name).withCString { openat(directory, $0, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK) }
        guard file >= 0 else { throw ImagePreviewError.unavailable }
        var info = stat()
        guard fstat(file, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else { Darwin.close(file); throw ImagePreviewError.unavailable }
        guard info.st_size > 0 && info.st_size <= 50 * 1024 * 1024 else { Darwin.close(file); throw ImagePreviewError.size }
        fd = file; before = info; self.cancelled = cancelled
    }
    deinit { Darwin.close(fd) }
    func read(_ buffer: UnsafeMutableRawPointer, position: off_t, count: Int) -> Int {
        lock.lock(); defer { lock.unlock() }
        guard !cancelled(), ProcessInfo.processInfo.systemUptime < deadline, position >= 0, position < before.st_size, count > 0, budget > 0 else { return 0 }
        let amount = min(count, budget, Int(before.st_size - position), 64 * 1024)
        let result = pread(fd, buffer, amount, position)
        if result > 0 { budget -= result }
        return max(0, result)
    }
    func unchanged() -> Bool {
        var now = stat()
        return fstat(fd, &now) == 0 && now.st_size == before.st_size &&
            now.st_mtimespec.tv_sec == before.st_mtimespec.tv_sec && now.st_mtimespec.tv_nsec == before.st_mtimespec.tv_nsec &&
            now.st_ctimespec.tv_sec == before.st_ctimespec.tv_sec && now.st_ctimespec.tv_nsec == before.st_ctimespec.tv_nsec
    }
}

final class ImagePreviewService: ImagePreviewClient {
    static let pixelEdge = 512
    static let cacheCount = 16
    static let cacheBytes = 16 * 1024 * 1024
    private let queue = DispatchQueue(label: "LanTrans.image.preview", qos: .utility)
    private let lock = NSLock()
    private var epoch: UInt64 = 0
    private var pending = 0
#if LANTRANS_GUI_TEST
    private let beforeDecode: (() -> Void)?
    init(beforeDecode: (() -> Void)? = nil) { self.beforeDecode = beforeDecode }
#else
    init() {}
#endif
    private func current(_ ticket: UInt64) -> Bool { lock.lock(); defer { lock.unlock() }; return epoch == ticket }
    func cancelAll() { lock.lock(); epoch &+= 1; lock.unlock() }
    func request(_ url: URL, expectedName: String, completion: @escaping (Result<ImageThumbnail, ImagePreviewError>) -> Void) {
        lock.lock()
        guard pending < 8 else { lock.unlock(); DispatchQueue.main.async { completion(.failure(.busy)) }; return }
        pending += 1
        let ticket = epoch
        lock.unlock()
        queue.async { [self] in
#if LANTRANS_GUI_TEST
            if current(ticket) { beforeDecode?() }
#endif
            let result: Result<ImageThumbnail, ImagePreviewError>
            if current(ticket) { result = autoreleasepool { Self.decode(url, expectedName: expectedName, cancelled: { !self.current(ticket) }) } }
            else { result = .failure(.unavailable) }
            lock.lock(); pending -= 1; lock.unlock()
            DispatchQueue.main.async { [weak self] in guard self?.current(ticket) == true else { return }; completion(result) }
        }
    }
    static func decode(_ url: URL, expectedName: String, cancelled: @escaping () -> Bool = { false }) -> Result<ImageThumbnail, ImagePreviewError> {
        do {
            let expectedTypes = ["png":"public.png", "jpg":"public.jpeg", "jpeg":"public.jpeg", "gif":"com.compuserve.gif", "bmp":"com.microsoft.bmp"]
            guard let expected = expectedTypes[(expectedName as NSString).pathExtension.lowercased()] else { throw ImagePreviewError.type }
            let file = try PreviewFile(url, cancelled: cancelled)
            var callbacks = CGDataProviderDirectCallbacks(version: 0, getBytePointer: nil, releaseBytePointer: nil, getBytesAtPosition: { info, buffer, position, count in
                guard let info else { return 0 }
                return Unmanaged<PreviewFile>.fromOpaque(info).takeUnretainedValue().read(buffer, position: position, count: count)
            }, releaseInfo: { info in if let info { Unmanaged<PreviewFile>.fromOpaque(info).release() } })
            let opaque = Unmanaged.passRetained(file).toOpaque()
            guard let provider = CGDataProvider(directInfo: opaque, size: file.before.st_size, callbacks: &callbacks) else { Unmanaged<PreviewFile>.fromOpaque(opaque).release(); throw ImagePreviewError.unavailable }
            guard let source = CGImageSourceCreateWithDataProvider(provider, [kCGImageSourceShouldCache: false] as CFDictionary),
                CGImageSourceGetType(source) as String? == expected else { throw ImagePreviewError.type }
            guard CGImageSourceGetCount(source) > 0 && CGImageSourceGetCount(source) <= 512,
                let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                let w = properties[kCGImagePropertyPixelWidth] as? NSNumber,
                let h = properties[kCGImagePropertyPixelHeight] as? NSNumber else { throw ImagePreviewError.damaged }
            let width = w.uint64Value, height = h.uint64Value
            guard width > 0 && height > 0 && width <= 16384 && height <= 16384 && width * height <= 40_000_000 else { throw ImagePreviewError.dimensions }
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: pixelEdge, kCGImageSourceShouldCacheImmediately: true, kCGImageSourceShouldCache: false]
            guard !cancelled(), let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                thumbnail.width <= pixelEdge, thumbnail.height <= pixelEdge, thumbnail.width > 0, thumbnail.height > 0,
                let context = CGContext(data: nil, width: thumbnail.width, height: thumbnail.height, bitsPerComponent: 8,
                    bytesPerRow: thumbnail.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw ImagePreviewError.damaged }
            // Detach a bounded RGBA bitmap from ImageIO and the file provider.
            context.draw(thumbnail, in: CGRect(x: 0, y: 0, width: thumbnail.width, height: thumbnail.height))
            guard let bitmap = context.makeImage(), file.unchanged(), !cancelled() else { throw ImagePreviewError.unavailable }
            return .success(ImageThumbnail(image: bitmap, width: Int(width), height: Int(height)))
        } catch let error as ImagePreviewError { return .failure(error) }
        catch { return .failure(.damaged) }
    }
}
