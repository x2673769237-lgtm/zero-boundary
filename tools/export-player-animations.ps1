[CmdletBinding()]
param([string]$SourceDirectory = '', [string]$OutputDirectory = '')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $OutputDirectory) { $OutputDirectory = Join-Path $projectRoot 'art\protagonist\animations' }
if (-not $SourceDirectory) { $SourceDirectory = Join-Path $OutputDirectory 'source' }
Add-Type -AssemblyName System.Drawing
if (-not ('PlayerAtlasExport' -as [type])) {
    $drawingReferences = @([Drawing.Bitmap].Assembly.Location, [Drawing.Color].Assembly.Location)
    $drawingReferences += @([Drawing.Bitmap].GetInterfaces() | ForEach-Object { $_.Assembly } | Where-Object { $_.GetName().Name -like 'System.Private.Windows.*' } | ForEach-Object Location)
    Add-Type -ReferencedAssemblies ($drawingReferences | Select-Object -Unique) -TypeDefinition @'
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
public static class PlayerAtlasExport {
    static readonly Color[] Palette = Array.ConvertAll(new string[]{"0C1823","132532","172D39","1B2B36","263A49","314553","344C5B","405C6B","496873","597783","647F8C","748E96","8DA9B2","9EB5BA","BED6D7","D8F7EF","F2FFF6","47646A","59BAAD","7BF0DB","98F9E3","3B3C3B","66635B","8C8070","AA9C85"}, s => ColorTranslator.FromHtml("#"+s));
    static Color Snap(Color c) {
        int distance=int.MaxValue; Color best=Palette[0];
        foreach(Color p in Palette){ int dr=c.R-p.R,dg=c.G-p.G,db=c.B-p.B; int d=dr*dr*2+dg*dg*3+db*db*2; if(d<distance){distance=d;best=p;} }
        return best;
    }
    static Rectangle Bounds(Bitmap b, Rectangle cell) {
        int l=cell.Right,t=cell.Bottom,r=cell.Left-1,bot=cell.Top-1;
        for(int y=cell.Top;y<cell.Bottom;y++) for(int x=cell.Left;x<cell.Right;x++) if(b.GetPixel(x,y).A>=128){l=Math.Min(l,x);t=Math.Min(t,y);r=Math.Max(r,x);bot=Math.Max(bot,y);}
        if(r<l) throw new InvalidDataException("Empty source cell: "+cell.ToString());
        return Rectangle.FromLTRB(l,t,r+1,bot+1);
    }
    public static void Export(string source, string output, string frames, int columns, int rows, string kind) {
        Directory.CreateDirectory(frames);
        string[] faces={"south","north","west","east"};
        using(var input=new Bitmap(source)) using(var atlas=new Bitmap(columns*48,rows*48,PixelFormat.Format32bppArgb)) {
            var boxes=new Rectangle[rows,columns];
            for(int row=0;row<rows;row++) for(int col=0;col<columns;col++) {
                int l=(int)Math.Round((double)col*input.Width/columns),r=(int)Math.Round((double)(col+1)*input.Width/columns);
                int t=(int)Math.Round((double)row*input.Height/rows),b=(int)Math.Round((double)(row+1)*input.Height/rows);
                boxes[row,col]=Bounds(input,Rectangle.FromLTRB(l,t,r,b));
            }
            for(int row=0;row<rows;row++) {
                double fixedScale=30.0/boxes[row,0].Height;
                if(kind=="death") for(int c=0;c<columns;c++) fixedScale=Math.Min(fixedScale,42.0/boxes[row,c].Width);
                for(int col=0;col<columns;col++) {
                    Rectangle box=boxes[row,col];
                    double scale=kind=="walk" ? Math.Min(26.0/box.Width,30.0/box.Height) : fixedScale;
                    scale=Math.Min(scale,Math.Min(42.0/box.Width,36.0/box.Height));
                    int w=Math.Max(1,(int)Math.Round(box.Width*scale)),h=Math.Max(1,(int)Math.Round(box.Height*scale));
                    int left=24-w/2,top=38-h;
                    using(var frame=new Bitmap(48,48,PixelFormat.Format32bppArgb)) {
                        for(int y=0;y<h;y++) for(int x=0;x<w;x++) {
                            int sx=box.Left+Math.Min(box.Width-1,(int)((x+0.5)*box.Width/w));
                            int sy=box.Top+Math.Min(box.Height-1,(int)((y+0.5)*box.Height/h));
                            Color color=input.GetPixel(sx,sy);
                            if(color.A<128) continue;
                            Color pixel=Snap(color);
                            frame.SetPixel(left+x,top+y,pixel);
                            atlas.SetPixel(col*48+left+x,row*48+top+y,pixel);
                        }
                        string name=(kind=="death"?"shared":faces[row])+"_"+col.ToString()+".png";
                        frame.Save(Path.Combine(frames,name),ImageFormat.Png);
                    }
                }
            }
            atlas.Save(output,ImageFormat.Png);
        }
    }
}
'@
}
foreach ($sheet in @(@('walk',4,4),@('actions',6,4),@('death',4,1))) {
    $name = [string]$sheet[0]
    $source = Join-Path $SourceDirectory "$name-source.png"
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing generated source sheet: $source" }
    [PlayerAtlasExport]::Export($source, (Join-Path $OutputDirectory "$name.png"), (Join-Path $OutputDirectory "frames\$name"), [int]$sheet[1], [int]$sheet[2], $name)
    Write-Output "Exported $name : $([int]$sheet[1]*48)x$([int]$sheet[2]*48), 48px cells, anchor(24,36)"
}
