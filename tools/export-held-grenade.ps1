[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Add-Type -AssemblyName System.Drawing
if (-not ('HeldGrenadeExport' -as [type])) {
    $references = @([Drawing.Bitmap].Assembly.Location, [Drawing.Color].Assembly.Location)
    $references += @([Drawing.Bitmap].GetInterfaces() | ForEach-Object { $_.Assembly } | Where-Object { $_.GetName().Name -like 'System.Private.Windows.*' } | ForEach-Object Location)
    Add-Type -ReferencedAssemblies ($references | Select-Object -Unique) -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
public static class HeldGrenadeExport {
    static readonly Color[] Palette=Array.ConvertAll(new string[]{"10212B","142630","263A49","314553","405764","597783","748E96","9EB5BA","BED6D7","4C5746","65745A","839174","7BBCA2"},s=>ColorTranslator.FromHtml("#"+s));
    static Color Snap(Color c){int best=int.MaxValue;Color found=Palette[0];foreach(Color p in Palette){int r=c.R-p.R,g=c.G-p.G,b=c.B-p.B,d=r*r+g*g+b*b;if(d<best){best=d;found=p;}}return found;}
    public static void Export(string source,string destination){using(var input=new Bitmap(source))using(var output=new Bitmap(64,16,PixelFormat.Format32bppArgb)){int l=input.Width,t=input.Height,r=-1,b=-1;for(int y=0;y<input.Height;y++)for(int x=0;x<input.Width;x++)if(input.GetPixel(x,y).A>=128){l=Math.Min(l,x);t=Math.Min(t,y);r=Math.Max(r,x);b=Math.Max(b,y);}if(r<l)throw new InvalidOperationException("Empty source image");for(int y=0;y<9;y++)for(int x=0;x<7;x++){int sx=l+Math.Min(r-l,(int)((x+.5)*(r-l+1)/7)),sy=t+Math.Min(b-t,(int)((y+.5)*(b-t+1)/9));Color c=input.GetPixel(sx,sy);if(c.A>=128)output.SetPixel(7+x,4+y,Snap(c));}output.Save(destination,ImageFormat.Png);}}
}
'@
}
[HeldGrenadeExport]::Export((Join-Path $projectRoot 'art\weapons\source\grenade-source.png'), (Join-Path $projectRoot 'art\weapons\grenade-held.png'))
Write-Output 'Held grenade: 64x16 canvas, 7x9 silhouette, pivot(8,8), grip(2,1).'
