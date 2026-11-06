[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Add-Type -AssemblyName System.Drawing
if (-not ('RiftRifleExport' -as [type])) {
    $references = @([Drawing.Bitmap].Assembly.Location, [Drawing.Color].Assembly.Location)
    $references += @([Drawing.Bitmap].GetInterfaces() | ForEach-Object { $_.Assembly } | Where-Object { $_.GetName().Name -like 'System.Private.Windows.*' } | ForEach-Object Location)
    Add-Type -ReferencedAssemblies ($references | Select-Object -Unique) -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
public static class RiftRifleExport {
    static readonly Color[] Palette=Array.ConvertAll(new string[]{"0C1823","10212B","172D39","253B48","314553","405764","526F7D","647F8C","748E96","8DA9B2","9EB5BA","BED6D7","D8F7EF","F2FFF6","398B83","59BAAD","7BF0DB","98F9E3","D1A05A"},s=>ColorTranslator.FromHtml("#"+s));
    static Color Snap(Color c){int best=int.MaxValue;Color found=Palette[0];foreach(Color p in Palette){int r=c.R-p.R,g=c.G-p.G,b=c.B-p.B,d=r*r*2+g*g*3+b*b*2;if(d<best){best=d;found=p;}}return found;}
    public static void Export(string source,string destination){using(var input=new Bitmap(source))using(var output=new Bitmap(64,24,PixelFormat.Format32bppArgb)){int l=input.Width,t=input.Height,r=-1,b=-1;for(int y=0;y<input.Height;y++)for(int x=0;x<input.Width;x++)if(input.GetPixel(x,y).A>=128){l=Math.Min(l,x);t=Math.Min(t,y);r=Math.Max(r,x);b=Math.Max(b,y);}if(r<l)throw new InvalidOperationException("Empty source");for(int y=0;y<9;y++)for(int x=0;x<24;x++){int sx=l+Math.Min(r-l,(int)((x+.5)*(r-l+1)/24)),sy=t+Math.Min(b-t,(int)((y+.5)*(b-t+1)/9));Color c=input.GetPixel(sx,sy);if(c.A>=128)output.SetPixel(4+x,4+y,Snap(c));}output.Save(destination,ImageFormat.Png);}}
}
'@
}
[RiftRifleExport]::Export((Join-Path $projectRoot 'art\weapons\source\ar08-rift-source.png'), (Join-Path $projectRoot 'art\weapons\ar08-rift-rifle.png'))
Write-Output 'AR08 Rift: 64x24 canvas, 24x9 compact sprite, pivot(8,7).'
