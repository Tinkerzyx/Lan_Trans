"""Derive separate add-action and plain-content SVG/WPF attachment icon sets."""
from copy import deepcopy
from pathlib import Path
import re
import shutil
from xml.etree import ElementTree as ET

ASSETS = Path(__file__).resolve().parents[1] / 'assets'
SVG = 'http://www.w3.org/2000/svg'
WPF = 'http://schemas.microsoft.com/winfx/2006/xaml/presentation'
ET.register_namespace('', SVG)


def parts(path):
    return re.findall(r'M\s.*?(?=\sM\s|$)', path)


def bounds(path):
    numbers = list(map(float, re.findall(r'-?\d+(?:\.\d+)?', path)))
    xs, ys = numbers[::2], numbers[1::2]
    return min(xs), min(ys), max(xs), max(ys)


def write_svg(name, root):
    root.find(f'{{{SVG}}}title').text = name
    ET.indent(root, space='  ')
    (ASSETS / (name + '.svg')).write_text(ET.tostring(root, encoding='unicode') + '\n', encoding='utf-8')


def write_wpf(name):
    root = ET.parse(ASSETS / (name + '.svg')).getroot()
    drawing = ET.Element('DrawingImage', xmlns=WPF)
    group = ET.SubElement(ET.SubElement(drawing, 'DrawingImage.Drawing'), 'DrawingGroup')
    ET.SubElement(group, 'GeometryDrawing', Brush='Transparent', Geometry='M 0 0 H 512 V 512 H 0 Z')

    def walk(element, inherited):
        style = dict(inherited)
        style.update(element.attrib)
        if element.tag == f'{{{SVG}}}path':
            attributes = {'Geometry': ('F0 ' if style.get('fill-rule') == 'evenodd' else '') + element.attrib['d']}
            if style.get('fill', 'black') != 'none':
                attributes['Brush'] = style.get('fill', 'Black')
            item = ET.SubElement(group, 'GeometryDrawing', **attributes)
            if style.get('stroke', 'none') != 'none':
                ET.SubElement(ET.SubElement(item, 'GeometryDrawing.Pen'), 'Pen', Brush=style['stroke'], Thickness=style.get('stroke-width', '1'), StartLineCap='Round', EndLineCap='Round', LineJoin='Round')
        for child in element:
            walk(child, style)

    walk(root, {})
    ET.indent(drawing, space='  ')
    (ASSETS / (name + '.xaml')).write_text(ET.tostring(drawing, encoding='unicode') + '\n', encoding='utf-8')


def main():
    for name in ('File', 'Image'):
        original = ASSETS / (name + 'Add.svg')
        if not original.exists():
            shutil.copyfile(ASSETS / (name + '.svg'), original)
    file_add = ET.parse(ASSETS / 'FileAdd.svg').getroot()
    file_path = file_add.find(f'{{{SVG}}}path')
    file_parts = parts(file_path.attrib['d'])
    plus = [part for part in file_parts if bounds(part) == (168.0, 168.0, 344.0, 344.0)]
    assert len(plus) == 1, 'Expected the approved file icon central plus'
    plain_file = deepcopy(file_add)
    plain_file.find(f'{{{SVG}}}path').set('d', ' '.join(part for part in file_parts if part != plus[0]))
    write_svg('File', plain_file)
    write_svg('FileAdd', file_add)

    folder_add = ET.parse(ASSETS / 'Folder.svg').getroot()
    # Reuse the exact file plus, centered in the folder body below its tab.
    count = [0]
    def translate(match):
        count[0] += 1
        value = int(match.group())
        return str(value + (48 if count[0] % 2 == 0 else 0))
    folder_plus = re.sub(r'\d+', translate, plus[0])
    assert bounds(folder_plus) == (168.0, 216.0, 344.0, 392.0)
    ET.SubElement(folder_add, f'{{{SVG}}}path', fill='#000000', d=folder_plus)
    write_svg('FolderAdd', folder_add)

    image_add = ET.parse(ASSETS / 'ImageAdd.svg').getroot()
    image_parts = parts(image_add.find(f'{{{SVG}}}path').attrib['d'])
    image_plus = [part for part in image_parts if bounds(part) == (320.0, 32.0, 469.0, 181.0)]
    assert len(image_plus) == 1, 'Expected the approved image icon upper-right plus'
    plain_image = deepcopy(image_add)
    plain_image.find(f'{{{SVG}}}path').set('d', ' '.join(part for part in image_parts if part != image_plus[0]))
    ET.SubElement(plain_image, f'{{{SVG}}}path', {'fill': 'none', 'stroke': '#000000', 'stroke-width': '32', 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'd': 'M 280 43 H 344 C 413 43 469 99 469 168 V 213'})
    write_svg('Image', plain_image)
    write_svg('ImageAdd', image_add)
    for name in ('File', 'FileAdd', 'Image', 'ImageAdd', 'Folder', 'FolderAdd'):
        write_wpf(name)
    print('PASS two SVG/WPF sets; folder plus copies exact 176x176 file plus; plain file/image remove their add marks')


if __name__ == '__main__':
    main()
