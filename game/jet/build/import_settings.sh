#!/bin/bash
# Writes import settings for the baked maps: VRAM compressed, mipmaps, normals as normal maps.
cd "$(dirname "$0")/../textures"
for f in *.png; do
hq=false; nm=2; case $f in *_albedo.png) hq=true;; *_normal.png) nm=1;; esac
[ -f $f.import ] && grep -q "compress/mode=2" $f.import && continue
cat > $f.import <<X
[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://jet/textures/$f"

[params]

compress/mode=2
compress/high_quality=$hq
compress/normal_map=$nm
mipmaps/generate=true
detect_3d/compress_to=0
X
done
