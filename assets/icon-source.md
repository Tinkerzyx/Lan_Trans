# Application icon source

The user supplied a blue folder, document, speech bubble and arrow image and requested a transparent-background PNG and Windows ICO for LanTrans.

The built-in image generation tool was used in edit mode. Final edit prompt:

> Clean up the alpha mask of this icon only. Delete all stray white patches ABOVE the straight top horizontal edge of the document. Delete all tiny blue/cyan specks and fringe OUTSIDE the folder silhouette including below the bottom horizontal edge. Make all outside pixels perfectly transparent and clean. Preserve the entire interior artwork and colors identically. Top document edge should be a perfectly straight horizontal line from its rounded top-left corner to the folded corner. Bottom folder edge should be a perfectly straight horizontal line between two round corners, with absolutely no pixels or specks beyond it. No new white or black backdrop; genuine alpha transparency. Do not add white shadows. Clean cutout quality.

The outer black background and white rounded-square plate are removed; the white document, speech bubble and arrow remain foreground elements. `LanTrans.png` retains the tool-generated alpha channel. `build/png-to-icon.ps1` only resizes and packages this PNG into seven 32-bit PNG-backed ICO frames; it does not remove backgrounds or redraw the artwork.

The user rejected the subsequent generated framing edit because it changed the edges. It is NOT the current source. `LanTrans-master.png` preserves the previously accepted transparent artwork. `build/fit-icon.ps1` deterministically crops its canvas to the main visible bounds, centered in a square with at least one dimension full. Every retained PNG pixel is checked against the original; no recoloring, outlines, redraw or generative processing is applied to this framing step. Only ICO export uses proportional resizing.

```powershell
.\build\png-to-icon.ps1 -SourcePath .\assets\LanTrans.png -OutputPath .\assets\LanTrans.ico
.\build.ps1
.\tests\branding.ps1
```
