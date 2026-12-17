using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Runtime.InteropServices;

/// <summary>
/// Local image split / crop / scale / convert. Prints a text report only.
/// Agents must not open the source or the outputs in a vision model unless
/// status is error, a size check fails, or the user asked for a visual check.
/// </summary>
public class ImgCutMain
{
    const int Alpha = 12;

    public static int Main(string[] args)
    {
        try
        {
            Console.OutputEncoding = new UTF8Encoding(false);
            return Run(args);
        }
        catch (Exception ex)
        {
            Console.WriteLine("status: error");
            Console.WriteLine("op: unknown");
            Console.WriteLine("error: " + OneLine(ex.Message));
            return 1;
        }
    }

    static int Run(string[] args)
    {
        if (args == null || args.Length == 0 || args[0] == "--help" || args[0] == "help" || args[0] == "-h")
        {
            Help();
            return args == null || args.Length == 0 ? 1 : 0;
        }
        string cmd = args[0];
        Opt opt = Opt.Parse(args);
        if (cmd == "split") return Split(opt);
        if (cmd == "crop") return Crop(opt);
        if (cmd == "scale") return Scale(opt);
        if (cmd == "convert") return ConvertFmt(opt);
        if (cmd == "sheet") return Sheet(opt);
        throw new Exception("unknown command: " + cmd);
    }

    static void Help()
    {
        Console.WriteLine("imgcut split|crop|scale|convert|sheet");
        Console.WriteLine("split   --src --out --cols --rows [--trim] [--start 1] [--force]");
        Console.WriteLine("crop    --src --out --x --y --w --h [--force]");
        Console.WriteLine("scale   --src --out --width --height [--mode fit|fill|stretch] [--filter box|nearest] [--force]");
        Console.WriteLine("convert --src --out [--format png|jpg|bmp] [--force]");
        Console.WriteLine("sheet   --src --cols --rows --map-out --map-canvas 64 [--foot bottom|pad4] [--dialog-out] [--bust 0.52] [--start 1] [--force]");
        Console.WriteLine("src may be a directory for scale and convert. Cache: <out>/.imgcut-cache.txt");
        Console.WriteLine("Do not send the pictures to a vision model when status is ok or cached.");
    }

    static int Split(Opt opt)
    {
        string src = opt.Req("src");
        string outDir = opt.Req("out");
        int cols = opt.Int("cols", 0);
        int rows = opt.Int("rows", 0);
        if (cols < 1 || rows < 1) throw new Exception("cols and rows must be >= 1");
        bool trim = opt.Has("trim");
        int start = opt.Int("start", 1);
        string key = "split|cols=" + cols + "|rows=" + rows + "|trim=" + (trim ? "1" : "0") + "|start=" + start;
        string cached;
        if (!opt.Has("force") && Cache.TryHit(outDir, src, key, out cached))
        {
            ReportCached(cached);
            return 0;
        }
        Pix pix = Pix.Load(src);
        List<OutFile> files = new List<OutFile>();
        string note = "";
        if (pix.W % cols != 0 || pix.H % rows != 0)
            note = "width or height is not divisible; the last column or row is shorter";
        int[] xs = Edges(pix.W, cols);
        int[] ys = Edges(pix.H, rows);
        int n = 0;
        for (int row = 0; row < rows; row++)
        {
            for (int col = 0; col < cols; col++)
            {
                int x0 = xs[col];
                int y0 = ys[row];
                int x1 = xs[col + 1];
                int y1 = ys[row + 1];
                int rx0 = x0, ry0 = y0, rx1 = x1, ry1 = y1;
                if (trim)
                {
                    int bx, by, bw, bh;
                    if (!Bounds(pix, x0, y0, x1, y1, Alpha, out bx, out by, out bw, out bh))
                        throw new Exception("empty cell row " + row + " col " + col);
                    rx0 = bx;
                    ry0 = by;
                    rx1 = bx + bw;
                    ry1 = by + bh;
                }
                int dw = rx1 - rx0;
                int dh = ry1 - ry0;
                Bitmap bmp = NewCanvas(dw, dh);
                CopyRect(pix, rx0, ry0, dw, dh, bmp, 0, 0);
                ZeroHiddenRgb(bmp);
                string path = Path.Combine(outDir, (start + n) + ".png");
                SavePng(bmp, path);
                bmp.Dispose();
                OutFile f = new OutFile();
                f.Name = (start + n) + ".png";
                f.W = dw;
                f.H = dh;
                f.Format = "png";
                f.Content = dw + "x" + dh;
                files.Add(f);
                n++;
            }
        }
        string payload = Payload(src, pix.W, pix.H, "png", outDir, files, note);
        Cache.Store(outDir, src, key, payload);
        Report("ok", payload);
        return 0;
    }

    static int Crop(Opt opt)
    {
        string src = opt.Req("src");
        string outPath = opt.Req("out");
        int x = opt.Int("x", -1);
        int y = opt.Int("y", -1);
        int w = opt.Int("w", 0);
        int h = opt.Int("h", 0);
        if (x < 0 || y < 0 || w < 1 || h < 1) throw new Exception("crop needs --x --y --w --h");
        string outDir = Path.GetDirectoryName(outPath);
        if (string.IsNullOrEmpty(outDir)) outDir = ".";
        string name = Path.GetFileName(outPath);
        string key = "crop|x=" + x + "|y=" + y + "|w=" + w + "|h=" + h + "|file=" + name;
        string cached;
        if (!opt.Has("force") && Cache.TryHit(outDir, src, key, out cached))
        {
            ReportCached(cached);
            return 0;
        }
        Pix pix = Pix.Load(src);
        if (x + w > pix.W || y + h > pix.H) throw new Exception("crop rect is outside the image");
        Bitmap bmp = NewCanvas(w, h);
        CopyRect(pix, x, y, w, h, bmp, 0, 0);
        ZeroHiddenRgb(bmp);
        SavePng(bmp, outPath);
        bmp.Dispose();
        List<OutFile> files = new List<OutFile>();
        OutFile f = new OutFile();
        f.Name = name;
        f.W = w;
        f.H = h;
        f.Format = "png";
        f.Content = w + "x" + h;
        files.Add(f);
        string payload = Payload(src, pix.W, pix.H, "png", outDir, files, "");
        Cache.Store(outDir, src, key, payload);
        Report("ok", payload);
        return 0;
    }

    static int Scale(Opt opt)
    {
        string src = opt.Req("src");
        string outPath = opt.Req("out");
        int width = opt.Int("width", 0);
        int height = opt.Int("height", 0);
        if (width < 1 || height < 1) throw new Exception("scale needs --width and --height");
        string mode = opt.Get("mode", "fit");
        string filter = opt.Get("filter", "box");
        if (Directory.Exists(src))
            return ScaleDir(src, outPath, width, height, mode, filter, opt.Has("force"));
        return ScaleOne(src, outPath, width, height, mode, filter, opt.Has("force"));
    }

    static int ScaleDir(string srcDir, string outDir, int width, int height, string mode, string filter, bool force)
    {
        string[] paths = ListImages(srcDir);
        if (paths.Length == 0) throw new Exception("no images in " + srcDir);
        string key = "scale-dir|w=" + width + "|h=" + height + "|mode=" + mode + "|filter=" + filter + "|n=" + paths.Length;
        string stamp = DirStamp(paths);
        string cached;
        if (!force && Cache.TryHit(outDir, stamp, key, out cached))
        {
            ReportCached(cached);
            return 0;
        }
        List<OutFile> files = new List<OutFile>();
        int sw = 0;
        int sh = 0;
        for (int i = 0; i < paths.Length; i++)
        {
            Pix pix = Pix.Load(paths[i]);
            if (i == 0) { sw = pix.W; sh = pix.H; }
            Bitmap bmp = FitBitmap(pix, width, height, mode, filter);
            ZeroHiddenRgb(bmp);
            string name = Path.GetFileNameWithoutExtension(paths[i]) + ".png";
            SavePng(bmp, Path.Combine(outDir, name));
            OutFile f = new OutFile();
            f.Name = name;
            f.W = bmp.Width;
            f.H = bmp.Height;
            f.Format = "png";
            f.Content = pix.W + "x" + pix.H;
            files.Add(f);
            if (bmp.Width != width || bmp.Height != height)
                throw new Exception("size mismatch " + name + " " + bmp.Width + "x" + bmp.Height);
            bmp.Dispose();
        }
        string payload = Payload(srcDir, sw, sh, "png", outDir, files, "batch " + files.Count);
        Cache.Store(outDir, stamp, key, payload);
        Report("ok", payload);
        return 0;
    }

    static int ScaleOne(string src, string outPath, int width, int height, string mode, string filter, bool force)
    {
        string outDir = Path.GetDirectoryName(outPath);
        if (string.IsNullOrEmpty(outDir)) outDir = ".";
        string name = Path.GetFileName(outPath);
        string key = "scale|w=" + width + "|h=" + height + "|mode=" + mode + "|filter=" + filter + "|file=" + name;
        string cached;
        if (!force && Cache.TryHit(outDir, src, key, out cached))
        {
            ReportCached(cached);
            return 0;
        }
        Pix pix = Pix.Load(src);
        Bitmap bmp = FitBitmap(pix, width, height, mode, filter);
        ZeroHiddenRgb(bmp);
        string ext = Path.GetExtension(outPath).ToLowerInvariant();
        if (ext == ".jpg" || ext == ".jpeg") SaveJpeg(bmp, outPath);
        else SavePng(bmp, outPath);
        if (bmp.Width != width || bmp.Height != height)
            throw new Exception("size mismatch " + bmp.Width + "x" + bmp.Height);
        List<OutFile> files = new List<OutFile>();
        OutFile f = new OutFile();
        f.Name = name;
        f.W = bmp.Width;
        f.H = bmp.Height;
        f.Format = ext == ".jpg" || ext == ".jpeg" ? "jpeg" : "png";
        f.Content = pix.W + "x" + pix.H;
        files.Add(f);
        bmp.Dispose();
        string payload = Payload(src, pix.W, pix.H, f.Format, outDir, files, "");
        Cache.Store(outDir, src, key, payload);
        Report("ok", payload);
        return 0;
    }

    static int ConvertFmt(Opt opt)
    {
        string src = opt.Req("src");
        string outPath = opt.Req("out");
        if (Directory.Exists(src))
            return ConvertDir(src, outPath, opt.Get("format", "png"), opt.Has("force"));
        return ConvertOne(src, outPath, opt.Has("force"));
    }

    static int ConvertDir(string srcDir, string outDir, string format, bool force)
    {
        string ext = ".png";
        string fmt = "png";
        if (format == "jpg" || format == "jpeg") { ext = ".jpg"; fmt = "jpeg"; }
        else if (format == "bmp") { ext = ".bmp"; fmt = "bmp"; }
        else if (format != "png") throw new Exception("format must be png, jpg, or bmp");
        string[] paths = ListImages(srcDir);
        if (paths.Length == 0) throw new Exception("no images in " + srcDir);
        string key = "convert-dir|format=" + fmt + "|n=" + paths.Length;
        string stamp = DirStamp(paths);
        string cached;
        if (!force && Cache.TryHit(outDir, stamp, key, out cached))
        {
            ReportCached(cached);
            return 0;
        }
        List<OutFile> files = new List<OutFile>();
        int sw = 0;
        int sh = 0;
        for (int i = 0; i < paths.Length; i++)
        {
            Pix pix = Pix.Load(paths[i]);
            if (i == 0) { sw = pix.W; sh = pix.H; }
            Bitmap bmp = NewCanvas(pix.W, pix.H);
            CopyRect(pix, 0, 0, pix.W, pix.H, bmp, 0, 0);
            string name = Path.GetFileNameWithoutExtension(paths[i]) + ext;
            string dest = Path.Combine(outDir, name);
            if (fmt == "jpeg") SaveJpeg(bmp, dest);
            else if (fmt == "bmp") SaveBmp(bmp, dest);
            else
            {
                ZeroHiddenRgb(bmp);
                SavePng(bmp, dest);
            }
            OutFile f = new OutFile();
            f.Name = name;
            f.W = bmp.Width;
            f.H = bmp.Height;
            f.Format = fmt;
            f.Content = pix.W + "x" + pix.H;
            files.Add(f);
            bmp.Dispose();
        }
        string payload = Payload(srcDir, sw, sh, fmt, outDir, files, "batch " + files.Count);
        Cache.Store(outDir, stamp, key, payload);
        Report("ok", payload);
        return 0;
    }

    static int ConvertOne(string src, string outPath, bool force)
    {
        string outDir = Path.GetDirectoryName(outPath);
        if (string.IsNullOrEmpty(outDir)) outDir = ".";
        string name = Path.GetFileName(outPath);
        string key = "convert|file=" + name;
        string cached;
        if (!force && Cache.TryHit(outDir, src, key, out cached))
        {
            ReportCached(cached);
            return 0;
        }
        Pix pix = Pix.Load(src);
        Bitmap bmp = NewCanvas(pix.W, pix.H);
        CopyRect(pix, 0, 0, pix.W, pix.H, bmp, 0, 0);
        string ext = Path.GetExtension(outPath).ToLowerInvariant();
        string fmt = "png";
        if (ext == ".jpg" || ext == ".jpeg")
        {
            SaveJpeg(bmp, outPath);
            fmt = "jpeg";
        }
        else if (ext == ".bmp")
        {
            SaveBmp(bmp, outPath);
            fmt = "bmp";
        }
        else
        {
            ZeroHiddenRgb(bmp);
            SavePng(bmp, outPath);
        }
        List<OutFile> files = new List<OutFile>();
        OutFile f = new OutFile();
        f.Name = name;
        f.W = bmp.Width;
        f.H = bmp.Height;
        f.Format = fmt;
        f.Content = pix.W + "x" + pix.H;
        files.Add(f);
        bmp.Dispose();
        string payload = Payload(src, pix.W, pix.H, fmt, outDir, files, "");
        Cache.Store(outDir, src, key, payload);
        Report("ok", payload);
        return 0;
    }

    static int Sheet(Opt opt)
    {
        string src = opt.Req("src");
        string mapOut = opt.Req("map-out");
        int cols = opt.Int("cols", 0);
        int rows = opt.Int("rows", 0);
        int canvas = opt.Int("map-canvas", 64);
        string foot = opt.Get("foot", "bottom");
        string dialogOut = opt.Get("dialog-out", "");
        double bust = opt.Dbl("bust", 0.52);
        int start = opt.Int("start", 1);
        if (cols < 1 || rows < 1) throw new Exception("cols and rows must be >= 1");
        if (canvas < 8) throw new Exception("map-canvas must be >= 8");
        if (foot != "bottom" && foot != "pad4") throw new Exception("foot must be bottom or pad4");
        bool wantDialog = dialogOut.Length > 0 && bust > 0;
        string key = "sheet|cols=" + cols + "|rows=" + rows + "|canvas=" + canvas + "|foot=" + foot
            + "|bust=" + bust.ToString("0.###") + "|start=" + start + "|dialog=" + dialogOut;
        string cached;
        if (!opt.Has("force") && Cache.TryHit(mapOut, src, key, out cached))
        {
            if (!wantDialog || DialogFilesExist(dialogOut, cached))
            {
                ReportCached(cached);
                return 0;
            }
        }
        Pix pix = Pix.Load(src);
        if (pix.W % cols != 0 || pix.H % rows != 0)
            throw new Exception("sheet grid does not divide the image; got " + pix.W + "x" + pix.H);
        int[] xs = Edges(pix.W, cols);
        int[] ys = Edges(pix.H, rows);
        int cells = cols * rows;
        int[] bx = new int[cells];
        int[] by = new int[cells];
        int[] bw = new int[cells];
        int[] bh = new int[cells];
        int[] cx0 = new int[cells];
        int[] cy0 = new int[cells];
        int[] cx1 = new int[cells];
        int[] cy1 = new int[cells];
        int maxH = 1;
        int maxW = 1;
        int n = 0;
        for (int row = 0; row < rows; row++)
        {
            for (int col = 0; col < cols; col++)
            {
                cx0[n] = xs[col];
                cy0[n] = ys[row];
                cx1[n] = xs[col + 1];
                cy1[n] = ys[row + 1];
                int x, y, w, h;
                if (!Bounds(pix, cx0[n], cy0[n], cx1[n], cy1[n], Alpha, out x, out y, out w, out h))
                    throw new Exception("empty cell row " + row + " col " + col);
                x = Math.Max(cx0[n], x - 1);
                y = Math.Max(cy0[n], y - 1);
                int r = Math.Min(cx1[n], x + w + 2);
                int b = Math.Min(cy1[n], y + h + 2);
                bx[n] = x;
                by[n] = y;
                bw[n] = r - x;
                bh[n] = b - y;
                if (bh[n] > maxH) maxH = bh[n];
                if (bw[n] > maxW) maxW = bw[n];
                n++;
            }
        }
        int target = foot == "pad4" ? canvas - 5 : canvas - 1;
        if (target < 1) throw new Exception("canvas too small for foot mode");
        double scale = (double)target / (double)maxH;
        if ((double)maxW * scale > (double)(canvas - 2))
            scale = (double)(canvas - 2) / (double)maxW;
        List<OutFile> files = new List<OutFile>();
        for (int i = 0; i < cells; i++)
        {
            int dw = Math.Max(1, (int)Math.Round(bw[i] * scale));
            int dh = Math.Max(1, (int)Math.Round(bh[i] * scale));
            if (dw > canvas) dw = canvas;
            if (dh > canvas) dh = canvas;
            int dx = (canvas - dw) / 2;
            int dy = foot == "pad4" ? (canvas - 4 - dh) : (canvas - dh);
            if (dy < 0) dy = 0;
            Bitmap map = NewCanvas(canvas, canvas);
            Blit(pix, bx[i], by[i], bw[i], bh[i], map, dx, dy, dw, dh, false);
            ZeroHiddenRgb(map);
            if (map.Width != canvas || map.Height != canvas)
                throw new Exception("map size mismatch");
            string mapName = (start + i) + ".png";
            SavePng(map, Path.Combine(mapOut, mapName));
            map.Dispose();
            OutFile mf = new OutFile();
            mf.Name = "map/" + mapName;
            mf.W = canvas;
            mf.H = canvas;
            mf.Format = "png";
            mf.Content = dw + "x" + dh;
            files.Add(mf);
            if (wantDialog)
            {
                Bitmap bustBmp = MakeBust(pix, bx[i], by[i], bw[i], bh[i], cx0[i], cy0[i], cx1[i], cy1[i], bust);
                ZeroHiddenRgb(bustBmp);
                if (bustBmp.Width != bustBmp.Height || bustBmp.Width < 8)
                    throw new Exception("dialog portrait is not a usable square");
                string dlgName = (start + i) + ".png";
                SavePng(bustBmp, Path.Combine(dialogOut, dlgName));
                OutFile df = new OutFile();
                df.Name = "dialog/" + dlgName;
                df.W = bustBmp.Width;
                df.H = bustBmp.Height;
                df.Format = "png";
                df.Content = bustBmp.Width + "x" + bustBmp.Height;
                files.Add(df);
                bustBmp.Dispose();
            }
        }
        string note = "foot=" + foot + " scale=" + scale.ToString("0.####") + " cells=" + cells;
        string payload = Payload(src, pix.W, pix.H, "png", mapOut, files, note);
        if (wantDialog) payload = payload + "|dialog_dir=" + dialogOut;
        Cache.Store(mapOut, src, key, payload);
        Report("ok", payload);
        return 0;
    }

    static Bitmap MakeBust(Pix pix, int bx, int by, int bw, int bh, int cellX0, int cellY0, int cellX1, int cellY1, double fraction)
    {
        int y1 = by + (int)Math.Round(bh * fraction) - 1;
        if (y1 < by) y1 = by;
        if (y1 >= cellY1) y1 = cellY1 - 1;
        int minX, minY, rw, rh;
        if (!Bounds(pix, bx, by, bx + bw, y1 + 1, Alpha, out minX, out minY, out rw, out rh))
            throw new Exception("empty bust");
        minX = Math.Max(cellX0, minX - 2);
        minY = Math.Max(cellY0, minY - 2);
        int maxX = Math.Min(cellX1 - 1, minX + rw + 3);
        int maxY = Math.Min(cellY1 - 1, minY + rh + 3);
        int bodyW = maxX - minX + 1;
        int bodyH = maxY - minY + 1;
        int pad = Math.Max(8, (int)Math.Round(Math.Max(bodyW, bodyH) * 0.08));
        int side = Math.Max(bodyW, bodyH) + pad * 2;
        int cx = (minX + maxX) / 2;
        int left = cx - side / 2;
        int top = minY - pad;
        int cellW = cellX1 - cellX0;
        int cellH = cellY1 - cellY0;
        if (side > cellW) side = cellW;
        if (side > cellH) side = cellH;
        if (left < cellX0) left = cellX0;
        if (top < cellY0) top = cellY0;
        if (left + side > cellX1) left = cellX1 - side;
        if (top + side > cellY1) top = cellY1 - side;
        Bitmap bmp = NewCanvas(side, side);
        CopyRect(pix, left, top, side, side, bmp, 0, 0);
        return bmp;
    }

    static Bitmap FitBitmap(Pix pix, int width, int height, string mode, string filter)
    {
        bool nearest = filter == "nearest";
        Bitmap bmp = NewCanvas(width, height);
        if (mode == "stretch")
        {
            Blit(pix, 0, 0, pix.W, pix.H, bmp, 0, 0, width, height, nearest);
            return bmp;
        }
        double sx = (double)width / (double)pix.W;
        double sy = (double)height / (double)pix.H;
        double s = mode == "fill" ? Math.Max(sx, sy) : Math.Min(sx, sy);
        int dw = Math.Max(1, (int)Math.Round(pix.W * s));
        int dh = Math.Max(1, (int)Math.Round(pix.H * s));
        if (mode == "fill")
        {
            int cropW = Math.Max(1, (int)Math.Round(width / s));
            int cropH = Math.Max(1, (int)Math.Round(height / s));
            if (cropW > pix.W) cropW = pix.W;
            if (cropH > pix.H) cropH = pix.H;
            int ox = (pix.W - cropW) / 2;
            int oy = (pix.H - cropH) / 2;
            Blit(pix, ox, oy, cropW, cropH, bmp, 0, 0, width, height, nearest);
            return bmp;
        }
        int dx = (width - dw) / 2;
        int dy = (height - dh) / 2;
        Blit(pix, 0, 0, pix.W, pix.H, bmp, dx, dy, dw, dh, nearest);
        return bmp;
    }

    static int[] Edges(int length, int parts)
    {
        int baseLen = length / parts;
        int extra = length % parts;
        int[] edges = new int[parts + 1];
        edges[0] = 0;
        for (int i = 0; i < parts; i++)
        {
            int add = baseLen;
            if (i == parts - 1) add += extra;
            edges[i + 1] = edges[i] + add;
        }
        return edges;
    }

    static bool Bounds(Pix pix, int x0, int y0, int x1, int y1, int alpha, out int x, out int y, out int w, out int h)
    {
        int minX = x1, minY = y1, maxX = x0 - 1, maxY = y0 - 1;
        for (int yy = y0; yy < y1; yy++)
        {
            int row = yy * pix.Stride;
            for (int xx = x0; xx < x1; xx++)
            {
                if (pix.Buf[row + xx * 4 + 3] > alpha)
                {
                    if (xx < minX) minX = xx;
                    if (yy < minY) minY = yy;
                    if (xx > maxX) maxX = xx;
                    if (yy > maxY) maxY = yy;
                }
            }
        }
        if (maxX < minX)
        {
            x = 0; y = 0; w = 0; h = 0;
            return false;
        }
        x = minX;
        y = minY;
        w = maxX - minX + 1;
        h = maxY - minY + 1;
        return true;
    }

    static void Blit(Pix src, int sx, int sy, int sw, int sh, Bitmap dst, int dx, int dy, int dw, int dh, bool nearest)
    {
        for (int y = 0; y < dh; y++)
        {
            for (int x = 0; x < dw; x++)
            {
                int a, r, g, b;
                if (nearest)
                {
                    int xx = sx + (int)((long)x * sw / dw);
                    int yy = sy + (int)((long)y * sh / dh);
                    if (xx >= sx + sw) xx = sx + sw - 1;
                    if (yy >= sy + sh) yy = sy + sh - 1;
                    int i = yy * src.Stride + xx * 4;
                    b = src.Buf[i];
                    g = src.Buf[i + 1];
                    r = src.Buf[i + 2];
                    a = src.Buf[i + 3];
                }
                else
                {
                    int x0 = sx + (int)((long)x * sw / dw);
                    int x1 = sx + (int)((long)(x + 1) * sw / dw);
                    int y0 = sy + (int)((long)y * sh / dh);
                    int y1 = sy + (int)((long)(y + 1) * sh / dh);
                    if (x1 <= x0) x1 = x0 + 1;
                    if (y1 <= y0) y1 = y0 + 1;
                    if (x1 > sx + sw) x1 = sx + sw;
                    if (y1 > sy + sh) y1 = sy + sh;
                    long rs = 0, gs = 0, bs = 0, asum = 0, count = 0;
                    for (int yy = y0; yy < y1; yy++)
                    {
                        int row = yy * src.Stride;
                        for (int xx = x0; xx < x1; xx++)
                        {
                            int i = row + xx * 4;
                            int aa = src.Buf[i + 3];
                            bs += src.Buf[i] * aa;
                            gs += src.Buf[i + 1] * aa;
                            rs += src.Buf[i + 2] * aa;
                            asum += aa;
                            count++;
                        }
                    }
                    if (count == 0 || asum == 0) continue;
                    a = (int)(asum / count);
                    r = (int)(rs / asum);
                    g = (int)(gs / asum);
                    b = (int)(bs / asum);
                }
                if (a <= 0) continue;
                if (a > 255) a = 255;
                if (r < 0) r = 0;
                if (r > 255) r = 255;
                if (g < 0) g = 0;
                if (g > 255) g = 255;
                if (b < 0) b = 0;
                if (b > 255) b = 255;
                dst.SetPixel(dx + x, dy + y, Color.FromArgb(a, r, g, b));
            }
        }
    }

    static void CopyRect(Pix src, int sx, int sy, int sw, int sh, Bitmap dst, int dx, int dy)
    {
        var rect = new Rectangle(0, 0, dst.Width, dst.Height);
        BitmapData data = dst.LockBits(rect, ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        int rowBytes = sw * 4;
        byte[] row = new byte[rowBytes];
        for (int y = 0; y < sh; y++)
        {
            Buffer.BlockCopy(src.Buf, (sy + y) * src.Stride + sx * 4, row, 0, rowBytes);
            Marshal.Copy(row, 0, IntPtr.Add(data.Scan0, ((dy + y) * data.Stride) + dx * 4), rowBytes);
        }
        dst.UnlockBits(data);
    }

    static void ZeroHiddenRgb(Bitmap bmp)
    {
        var rect = new Rectangle(0, 0, bmp.Width, bmp.Height);
        BitmapData data = bmp.LockBits(rect, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
        int n = data.Stride * bmp.Height;
        byte[] buf = new byte[n];
        Marshal.Copy(data.Scan0, buf, 0, n);
        for (int i = 0; i < n; i += 4)
        {
            if (buf[i + 3] == 0)
            {
                buf[i] = 0;
                buf[i + 1] = 0;
                buf[i + 2] = 0;
            }
        }
        Marshal.Copy(buf, 0, data.Scan0, n);
        bmp.UnlockBits(data);
    }

    static Bitmap NewCanvas(int w, int h)
    {
        return new Bitmap(w, h, PixelFormat.Format32bppArgb);
    }

    static void SavePng(Bitmap bmp, string path)
    {
        string dir = Path.GetDirectoryName(path);
        if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
        string tmp = path + ".writing.png";
        bmp.Save(tmp, ImageFormat.Png);
        if (File.Exists(path)) File.Delete(path);
        File.Move(tmp, path);
    }

    static void SaveJpeg(Bitmap bmp, string path)
    {
        string dir = Path.GetDirectoryName(path);
        if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
        Bitmap flat = new Bitmap(bmp.Width, bmp.Height, PixelFormat.Format24bppRgb);
        using (Graphics g = Graphics.FromImage(flat))
        {
            g.Clear(Color.White);
            g.DrawImage(bmp, 0, 0, bmp.Width, bmp.Height);
        }
        string tmp = path + ".writing.jpg";
        flat.Save(tmp, ImageFormat.Jpeg);
        flat.Dispose();
        if (File.Exists(path)) File.Delete(path);
        File.Move(tmp, path);
    }

    static void SaveBmp(Bitmap bmp, string path)
    {
        string dir = Path.GetDirectoryName(path);
        if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
        string tmp = path + ".writing.bmp";
        bmp.Save(tmp, ImageFormat.Bmp);
        if (File.Exists(path)) File.Delete(path);
        File.Move(tmp, path);
    }

    static string[] ListImages(string dir)
    {
        string[] all = Directory.GetFiles(dir);
        List<string> list = new List<string>();
        for (int i = 0; i < all.Length; i++)
        {
            string ext = Path.GetExtension(all[i]).ToLowerInvariant();
            if (ext == ".png" || ext == ".jpg" || ext == ".jpeg" || ext == ".bmp" || ext == ".gif")
            {
                string name = Path.GetFileName(all[i]);
                if (name.EndsWith(".writing.png") || name.EndsWith(".writing.jpg") || name.EndsWith(".writing.bmp"))
                    continue;
                list.Add(all[i]);
            }
        }
        list.Sort(StringComparer.OrdinalIgnoreCase);
        return list.ToArray();
    }

    static string DirStamp(string[] paths)
    {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < paths.Length; i++)
        {
            FileInfo fi = new FileInfo(paths[i]);
            sb.Append(fi.Name);
            sb.Append("|");
            sb.Append(fi.Length);
            sb.Append("|");
            sb.Append(fi.LastWriteTimeUtc.Ticks);
            sb.Append(";");
        }
        using (SHA256 sha = SHA256.Create())
        {
            byte[] hash = sha.ComputeHash(Encoding.UTF8.GetBytes(sb.ToString()));
            return Hex(hash);
        }
    }

    static string Payload(string src, int sw, int sh, string format, string outDir, List<OutFile> files, string note)
    {
        StringBuilder sb = new StringBuilder();
        sb.Append("src=").Append(src);
        sb.Append("|src_size=").Append(sw).Append("x").Append(sh);
        sb.Append("|format=").Append(format);
        sb.Append("|count=").Append(files.Count);
        sb.Append("|out_dir=").Append(outDir);
        sb.Append("|note=").Append(note);
        sb.Append("|files=");
        for (int i = 0; i < files.Count; i++)
        {
            if (i > 0) sb.Append(";");
            OutFile f = files[i];
            sb.Append(f.Name).Append(":").Append(f.W).Append("x").Append(f.H).Append(":").Append(f.Format).Append(":").Append(f.Content);
        }
        return sb.ToString();
    }

    static void Report(string status, string payload)
    {
        string[] parts = payload.Split('|');
        Console.WriteLine("status: " + status);
        string src = "";
        string srcSize = "";
        string format = "";
        string count = "";
        string outDir = "";
        string note = "";
        string files = "";
        string dialogDir = "";
        for (int i = 0; i < parts.Length; i++)
        {
            string p = parts[i];
            if (p.StartsWith("src=")) src = p.Substring(4);
            else if (p.StartsWith("src_size=")) srcSize = p.Substring(9);
            else if (p.StartsWith("format=")) format = p.Substring(7);
            else if (p.StartsWith("count=")) count = p.Substring(6);
            else if (p.StartsWith("out_dir=")) outDir = p.Substring(8);
            else if (p.StartsWith("note=")) note = p.Substring(5);
            else if (p.StartsWith("files=")) files = p.Substring(6);
            else if (p.StartsWith("dialog_dir=")) dialogDir = p.Substring(11);
        }
        Console.WriteLine("src: " + src);
        Console.WriteLine("src_size: " + srcSize);
        Console.WriteLine("format: " + format);
        Console.WriteLine("count: " + count);
        Console.WriteLine("out_dir: " + outDir);
        if (dialogDir.Length > 0) Console.WriteLine("dialog_dir: " + dialogDir);
        Console.WriteLine("files:");
        if (files.Length > 0)
        {
            string[] items = files.Split(';');
            for (int i = 0; i < items.Length; i++)
            {
                string[] bits = items[i].Split(':');
                if (bits.Length >= 3)
                    Console.WriteLine("  " + bits[0] + " " + bits[1] + " " + bits[2] + (bits.Length > 3 ? " content " + bits[3] : ""));
            }
        }
        if (note.Length > 0) Console.WriteLine("note: " + note);
        Console.WriteLine("error: none");
    }

    static void ReportCached(string payload)
    {
        Report("cached", payload);
    }

    static bool DialogFilesExist(string dialogOut, string payload)
    {
        int mark = payload.IndexOf("|files=");
        if (mark < 0) return false;
        string files = payload.Substring(mark + 7);
        int bar = files.IndexOf('|');
        if (bar >= 0) files = files.Substring(0, bar);
        string[] items = files.Split(';');
        for (int i = 0; i < items.Length; i++)
        {
            string[] bits = items[i].Split(':');
            if (bits.Length == 0) return false;
            if (bits[0].StartsWith("dialog/"))
            {
                string path = Path.Combine(dialogOut, bits[0].Substring(7));
                if (!File.Exists(path)) return false;
            }
        }
        return true;
    }

    static string OneLine(string text)
    {
        if (text == null) return "";
        return text.Replace("\r", " ").Replace("\n", " ");
    }

    static string Hex(byte[] hash)
    {
        StringBuilder sb = new StringBuilder(hash.Length * 2);
        for (int i = 0; i < hash.Length; i++) sb.Append(hash[i].ToString("x2"));
        return sb.ToString();
    }
}

class OutFile
{
    public string Name;
    public int W;
    public int H;
    public string Format;
    public string Content;
}

class Opt
{
    public Dictionary<string, string> Map = new Dictionary<string, string>();

    public static Opt Parse(string[] args)
    {
        Opt opt = new Opt();
        for (int i = 1; i < args.Length; i++)
        {
            string a = args[i];
            if (!a.StartsWith("--")) throw new Exception("unexpected argument: " + a);
            string name = a.Substring(2);
            if (i + 1 < args.Length && !args[i + 1].StartsWith("--"))
            {
                opt.Map[name] = args[i + 1];
                i++;
            }
            else opt.Map[name] = "1";
        }
        return opt;
    }

    public bool Has(string name)
    {
        return Map.ContainsKey(name);
    }

    public string Get(string name, string fallback)
    {
        if (!Map.ContainsKey(name)) return fallback;
        return Map[name];
    }

    public string Req(string name)
    {
        if (!Map.ContainsKey(name) || Map[name].Length == 0) throw new Exception("missing --" + name);
        return Map[name];
    }

    public int Int(string name, int fallback)
    {
        if (!Map.ContainsKey(name)) return fallback;
        int v;
        if (!int.TryParse(Map[name], out v)) throw new Exception("bad integer --" + name);
        return v;
    }

    public double Dbl(string name, double fallback)
    {
        if (!Map.ContainsKey(name)) return fallback;
        double v;
        if (!double.TryParse(Map[name], out v)) throw new Exception("bad number --" + name);
        return v;
    }
}

class Pix
{
    public int W;
    public int H;
    public int Stride;
    public byte[] Buf;

    public static Pix Load(string path)
    {
        if (!File.Exists(path)) throw new Exception("file not found: " + path);
        using (FileStream fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
        using (Image img = Image.FromStream(fs, false, false))
        {
            Bitmap bmp = new Bitmap(img.Width, img.Height, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.DrawImage(img, 0, 0, img.Width, img.Height);
            }
            Pix pix = FromBitmap(bmp);
            bmp.Dispose();
            return pix;
        }
    }

    public static Pix FromBitmap(Bitmap bmp)
    {
        Pix pix = new Pix();
        pix.W = bmp.Width;
        pix.H = bmp.Height;
        BitmapData data = bmp.LockBits(new Rectangle(0, 0, pix.W, pix.H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        pix.Stride = data.Stride;
        pix.Buf = new byte[data.Stride * pix.H];
        Marshal.Copy(data.Scan0, pix.Buf, 0, pix.Buf.Length);
        bmp.UnlockBits(data);
        return pix;
    }
}

class Cache
{
    public static bool TryHit(string outDir, string src, string key, out string payload)
    {
        payload = "";
        string path = CachePath(outDir);
        if (!File.Exists(path)) return false;
        string sha = Fingerprint(src);
        string[] lines = File.ReadAllLines(path);
        for (int i = 0; i < lines.Length; i++)
        {
            string line = lines[i];
            int t1 = line.IndexOf('\t');
            if (t1 < 0) continue;
            int t2 = line.IndexOf('\t', t1 + 1);
            if (t2 < 0) continue;
            if (line.Substring(0, t1) != sha) continue;
            if (line.Substring(t1 + 1, t2 - t1 - 1) != key) continue;
            payload = Unescape(line.Substring(t2 + 1));
            if (!OutputsExist(outDir, payload)) return false;
            return true;
        }
        return false;
    }

    public static void Store(string outDir, string src, string key, string payload)
    {
        Directory.CreateDirectory(outDir);
        string path = CachePath(outDir);
        string sha = Fingerprint(src);
        List<string> keep = new List<string>();
        if (File.Exists(path))
        {
            string[] lines = File.ReadAllLines(path);
            for (int i = 0; i < lines.Length; i++)
            {
                string line = lines[i];
                int t1 = line.IndexOf('\t');
                int t2 = t1 < 0 ? -1 : line.IndexOf('\t', t1 + 1);
                bool same = t1 > 0 && t2 > t1 && line.Substring(0, t1) == sha && line.Substring(t1 + 1, t2 - t1 - 1) == key;
                if (!same && line.Length > 0) keep.Add(line);
            }
        }
        keep.Add(sha + "\t" + key + "\t" + Escape(payload));
        if (keep.Count > 200) keep.RemoveRange(0, keep.Count - 200);
        File.WriteAllLines(path, keep.ToArray());
    }

    static bool OutputsExist(string outDir, string payload)
    {
        int mark = payload.IndexOf("|files=");
        if (mark < 0) return false;
        string files = payload.Substring(mark + 7);
        int bar = files.IndexOf('|');
        if (bar >= 0) files = files.Substring(0, bar);
        if (files.Length == 0) return false;
        string[] items = files.Split(';');
        for (int i = 0; i < items.Length; i++)
        {
            string[] bits = items[i].Split(':');
            if (bits.Length == 0 || bits[0].Length == 0) return false;
            string name = bits[0];
            if (name.StartsWith("map/")) name = name.Substring(4);
            else if (name.StartsWith("dialog/")) continue;
            string full = Path.Combine(outDir, name);
            if (!File.Exists(full)) return false;
        }
        return true;
    }

    static string Fingerprint(string src)
    {
        if (File.Exists(src))
        {
            using (SHA256 sha = SHA256.Create())
            using (FileStream fs = File.OpenRead(src))
            {
                return Hex(sha.ComputeHash(fs));
            }
        }
        return src;
    }

    static string Hex(byte[] hash)
    {
        StringBuilder sb = new StringBuilder(hash.Length * 2);
        for (int i = 0; i < hash.Length; i++) sb.Append(hash[i].ToString("x2"));
        return sb.ToString();
    }

    static string CachePath(string outDir)
    {
        return Path.Combine(outDir, ".imgcut-cache.txt");
    }

    static string Escape(string text)
    {
        return text.Replace("\\", "\\\\").Replace("\t", "\\t").Replace("\r", "").Replace("\n", "\\n");
    }

    static string Unescape(string text)
    {
        StringBuilder sb = new StringBuilder(text.Length);
        for (int i = 0; i < text.Length; i++)
        {
            if (text[i] == '\\' && i + 1 < text.Length)
            {
                char n = text[i + 1];
                if (n == 't') { sb.Append('\t'); i++; continue; }
                if (n == 'n') { sb.Append('\n'); i++; continue; }
                if (n == '\\') { sb.Append('\\'); i++; continue; }
            }
            sb.Append(text[i]);
        }
        return sb.ToString();
    }
}
