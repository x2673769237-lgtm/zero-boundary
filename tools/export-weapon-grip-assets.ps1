[CmdletBinding()]
param([switch]$PistolOnly)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Add-Type -AssemblyName System.Drawing
if (-not ('GripAssetExport' -as [type])) {
    $references = @([Drawing.Bitmap].Assembly.Location, [Drawing.Color].Assembly.Location)
    $references += @([Drawing.Bitmap].GetInterfaces() | ForEach-Object { $_.Assembly } | Where-Object { $_.GetName().Name -like 'System.Private.Windows.*' } | ForEach-Object Location)
    Add-Type -ReferencedAssemblies ($references | Select-Object -Unique) -TypeDefinition @'
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Imaging;
public static class GripAssetExport {
    static readonly Color[] Palette=Array.ConvertAll(new string[]{"0C1823","132532","172D39","1B2B36","263A49","314553","344C5B","405C6B","496873","597783","647F8C","748E96","8DA9B2","9EB5BA","BED6D7","D8F7EF","F2FFF6","47646A","59BAAD","7BF0DB","98F9E3","3B3C3B","66635B","8C8070","AA9C85"},s=>ColorTranslator.FromHtml("#"+s));
    static Color Snap(Color c){int best=int.MaxValue;Color result=Palette[0];foreach(Color p in Palette){int r=c.R-p.R,g=c.G-p.G,b=c.B-p.B,d=r*r*2+g*g*3+b*b*2;if(d<best){best=d;result=p;}}return result;}
    static Rectangle Bounds(Bitmap image,Rectangle region){int l=region.Right,t=region.Bottom,r=-1,b=-1;for(int y=region.Top;y<region.Bottom;y++)for(int x=region.Left;x<region.Right;x++)if(image.GetPixel(x,y).A>=128){l=Math.Min(l,x);t=Math.Min(t,y);r=Math.Max(r,x);b=Math.Max(b,y);}if(r<l)throw new InvalidDataException("Empty source region");return Rectangle.FromLTRB(l,t,r+1,b+1);}
    static void Blit(Bitmap src,Rectangle crop,Bitmap dest,int x0,int y0,int w,int h){for(int y=0;y<h;y++)for(int x=0;x<w;x++){int sx=crop.Left+Math.Min(crop.Width-1,(int)((x+.5)*crop.Width/w)),sy=crop.Top+Math.Min(crop.Height-1,(int)((y+.5)*crop.Height/h));Color c=src.GetPixel(sx,sy);if(c.A>=128)dest.SetPixel(x0+x,y0+y,Snap(c));}}
    public static void Pistol(string source,string destination){using(var input=new Bitmap(source))using(var output=new Bitmap(64,16,PixelFormat.Format32bppArgb)){var crop=Bounds(input,new Rectangle(0,0,input.Width,input.Height));Blit(input,crop,output,8,3,20,10);output.Save(destination,ImageFormat.Png);}}
    public static void Torso(string basis,string east,string destination){using(var original=new Bitmap(basis))using(var fixedEast=new Bitmap(east))using(var output=new Bitmap(192,48,PixelFormat.Format32bppArgb)){for(int cell=0;cell<4;cell++){Bitmap src=cell==3?fixedEast:original;int left=(int)Math.Round((double)cell*src.Width/4),right=(int)Math.Round((double)(cell+1)*src.Width/4);var crop=Bounds(src,Rectangle.FromLTRB(left,0,right,src.Height));double scale=Math.Min(26.0/crop.Width,22.0/crop.Height);int w=Math.Max(1,(int)Math.Round(crop.Width*scale)),h=Math.Max(1,(int)Math.Round(crop.Height*scale));Blit(src,crop,output,cell*48+24-w/2,8,w,h);}output.Save(destination,ImageFormat.Png);}}
}
'@
}
$weaponRoot = Join-Path $projectRoot 'art\weapons'
$torsoRoot = Join-Path $projectRoot 'art\protagonist\holding'
[GripAssetExport]::Pistol((Join-Path $weaponRoot 'source\k9-source.png'), (Join-Path $weaponRoot 'k9-pulse-pistol.png'))
Write-Output 'K9: 64x16, pivot(8,8), 20x10 silhouette.'
if (-not $PistolOnly) {
    [GripAssetExport]::Torso((Join-Path $torsoRoot 'source\torso-base.png'),(Join-Path $torsoRoot 'source\torso-east-source.png'),(Join-Path $torsoRoot 'torso.png'))
    Write-Output 'Torso: 192x48, south/north/west/east, 48px cells, anchor(24,36).'
}
