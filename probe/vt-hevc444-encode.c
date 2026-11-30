/* probe-hevc-encoders: which VideoToolbox HEVC encoders does this Mac have, and do they encode
 * 4:2:0 and 4:4:4, 8 and 10 bit, in software only and with hardware allowed?
 *
 * 1. Lists the HEVC encoders (VTCopyVideoEncoderList): id, name, hardware flag, full entry.
 * 2. For each mode (420-8, 420-10, 444-8, 444-10) x (sw-only, hw-allowed): a 1920x1080 HEVC
 *    VTCompressionSession with the matching full-range bi-planar pixel format and profile, 30
 *    frames of a synthetic pattern, Annex B written to vt-<mode>-<sw|hw>.h265; prints the encoder
 *    id the session chose, whether it uses hardware, the profile it reports, and fps.
 *    The 4:4:4 profile constants are not in the public headers: they are looked up with dlsym
 *    (kVTProfileLevel_HEVC_Main444_AutoLevel, kVTProfileLevel_HEVC_Main44410_AutoLevel); when the
 *    symbol is missing the plain string ("HEVC_Main444_AutoLevel") is tried and the log says so.
 * Every failure prints its OSStatus and the next case runs; the exit code is always 0.
 * Machine-readable lines: RESULT<TAB>mode<TAB>accel<TAB>status<TAB>encoder_id<TAB>using_hw<TAB>fps<TAB>file
 *
 *   clang -O2 -Wall vt-hevc444-encode.c -o vt-hevc444-encode -framework VideoToolbox \
 *     -framework CoreMedia -framework CoreVideo -framework CoreFoundation
 */
#include <dlfcn.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <CoreFoundation/CoreFoundation.h>
#include <CoreMedia/CoreMedia.h>
#include <CoreVideo/CoreVideo.h>
#include <VideoToolbox/VideoToolbox.h>

#define WIDTH 1920
#define HEIGHT 1080
#define FRAMES 30
#define FPS 60

struct mode
{
	const char* name;
	const char* profile_symbol; /* dlsym name */
	const char* profile_string; /* fallback when the symbol is missing */
	OSType pixfmt;
	int bits;
	int chroma444;
};

static const struct mode modes[] = {
	{ "420-8", "kVTProfileLevel_HEVC_Main_AutoLevel", "HEVC_Main_AutoLevel",
	  kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, 8, 0 },
	{ "420-10", "kVTProfileLevel_HEVC_Main10_AutoLevel", "HEVC_Main10_AutoLevel",
	  kCVPixelFormatType_420YpCbCr10BiPlanarFullRange, 10, 0 },
	{ "444-8", "kVTProfileLevel_HEVC_Main444_AutoLevel", "HEVC_Main444_AutoLevel",
	  kCVPixelFormatType_444YpCbCr8BiPlanarFullRange, 8, 1 },
	{ "444-10", "kVTProfileLevel_HEVC_Main44410_AutoLevel", "HEVC_Main44410_AutoLevel",
	  kCVPixelFormatType_444YpCbCr10BiPlanarFullRange, 10, 1 },
};

struct ctx
{
	FILE* f;
	int frames_out;
	int errors;
	int dropped;
	OSStatus last_err;
};

/* A CFStringRef constant looked up at run time: NULL when this macOS does not export it (keeps
 * the build independent of the SDK declaring it). */
static CFStringRef sym_string(const char* name)
{
	const CFStringRef* p = dlsym(RTLD_DEFAULT, name);
	return p ? *p : NULL;
}

static void cfstring(CFStringRef s, char* buf, size_t n)
{
	if (!s || !CFStringGetCString(s, buf, (CFIndex)n, kCFStringEncodingUTF8))
		snprintf(buf, n, "(none)");
}

static void print_cf(const char* prefix, CFTypeRef v)
{
	if (!v)
	{
		printf("%s(null)\n", prefix);
		return;
	}
	CFStringRef d = CFCopyDescription(v);
	CFIndex len = CFStringGetMaximumSizeForEncoding(CFStringGetLength(d), kCFStringEncodingUTF8) + 1;
	char* buf = malloc((size_t)len);
	if (buf && CFStringGetCString(d, buf, len, kCFStringEncodingUTF8))
		printf("%s%s\n", prefix, buf);
	free(buf);
	CFRelease(d);
}

static void fourcc(uint32_t v, char out[5])
{
	out[0] = (char)(v >> 24);
	out[1] = (char)(v >> 16);
	out[2] = (char)(v >> 8);
	out[3] = (char)v;
	out[4] = 0;
}

static double now(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}

static void list_encoders(void)
{
	CFArrayRef list = NULL;
	OSStatus st = VTCopyVideoEncoderList(NULL, &list);
	if (st != noErr || !list)
	{
		printf("VTCopyVideoEncoderList: OSStatus %d\n", (int)st);
		return;
	}
	CFIndex n = CFArrayGetCount(list);
	printf("VTCopyVideoEncoderList: %ld encoders, HEVC ones:\n", (long)n);
	for (CFIndex i = 0; i < n; i++)
	{
		CFDictionaryRef d = CFArrayGetValueAtIndex(list, i);
		CFNumberRef ct = CFDictionaryGetValue(d, kVTVideoEncoderList_CodecType);
		int32_t codec = 0;
		if (!ct || !CFNumberGetValue(ct, kCFNumberSInt32Type, &codec))
			continue;
		if ((uint32_t)codec != kCMVideoCodecType_HEVC && (uint32_t)codec != kCMVideoCodecType_HEVCWithAlpha)
			continue;
		char id[256], name[256], cc[5];
		cfstring(CFDictionaryGetValue(d, kVTVideoEncoderList_EncoderID), id, sizeof id);
		cfstring(CFDictionaryGetValue(d, kVTVideoEncoderList_DisplayName), name, sizeof name);
		CFStringRef hwkey = sym_string("kVTVideoEncoderList_IsHardwareAccelerated");
		CFBooleanRef hw = hwkey ? CFDictionaryGetValue(d, hwkey) : NULL;
		fourcc((uint32_t)codec, cc);
		printf("  encoder %s codec=%s name=\"%s\" hardware=%s\n", id, cc, name,
		       hw ? (CFBooleanGetValue(hw) ? "yes" : "no") : "(not given)");
		print_cf("    ", d);
	}
	CFRelease(list);
}

/* BT.709 full range, H.273: Y = round((2^n-1)E'Y), C = round((2^n-1)E'P + 2^(n-1)) */
static void ycc(double r, double g, double b, int bits, int out[3])
{
	const double kr = 0.2126, kb = 0.0722, kg = 1.0 - kr - kb;
	double y = kr * r + kg * g + kb * b;
	double pb = (b - y) / (2.0 * (1.0 - kb));
	double pr = (r - y) / (2.0 * (1.0 - kr));
	int m = (1 << bits) - 1, h = 1 << (bits - 1);
	double v[3] = { m * y, m * pb + h, m * pr + h };
	for (int i = 0; i < 3; i++)
	{
		int x = (int)(v[i] + 0.5);
		out[i] = x < 0 ? 0 : (x > m ? m : x);
	}
}

static inline void put(uint8_t* row, int x, int bits, int v)
{
	if (bits == 8)
		row[x] = (uint8_t)v;
	else
		((uint16_t*)row)[x] = (uint16_t)(v << 6); /* 10 bits in the high bits of 16 */
}

/* Blue background, red 1-px lines every 16 rows / 32 columns, a grey ramp at the bottom,
 * a white block moving 16 px per frame. */
static int fill(CVPixelBufferRef pb, const struct mode* m, int frame)
{
	int blue[3], red[3], white[3];
	ycc(0, 0, 1, m->bits, blue);
	ycc(1, 0, 0, m->bits, red);
	ycc(1, 1, 1, m->bits, white);
	if (CVPixelBufferLockBaseAddress(pb, 0) != kCVReturnSuccess)
		return -1;
	if (CVPixelBufferGetPlaneCount(pb) != 2)
	{
		CVPixelBufferUnlockBaseAddress(pb, 0);
		return -2;
	}
	const int bx = (frame * 16) % (WIDTH - 64);
	uint8_t* y0 = CVPixelBufferGetBaseAddressOfPlane(pb, 0);
	size_t ys = CVPixelBufferGetBytesPerRowOfPlane(pb, 0);
	for (int y = 0; y < HEIGHT; y++)
	{
		uint8_t* row = y0 + (size_t)y * ys;
		for (int x = 0; x < WIDTH; x++)
		{
			int v = blue[0];
			if (y >= HEIGHT * 3 / 4)
				v = (int)((double)x / (WIDTH - 1) * ((1 << m->bits) - 1) + 0.5);
			else if (x >= bx && x < bx + 64 && y >= 64 && y < 128)
				v = white[0];
			else if (y % 16 == 0 || x % 32 == 0)
				v = red[0];
			put(row, x, m->bits, v);
		}
	}
	const int k = m->chroma444 ? 1 : 2;
	uint8_t* c0 = CVPixelBufferGetBaseAddressOfPlane(pb, 1);
	size_t cs = CVPixelBufferGetBytesPerRowOfPlane(pb, 1);
	size_t cw = CVPixelBufferGetWidthOfPlane(pb, 1), ch = CVPixelBufferGetHeightOfPlane(pb, 1);
	const int mid = 1 << (m->bits - 1);
	for (size_t cy = 0; cy < ch; cy++)
	{
		uint8_t* row = c0 + cy * cs;
		int y = (int)cy * k;
		for (size_t cx = 0; cx < cw; cx++)
		{
			int x = (int)cx * k, cb = blue[1], cr = blue[2];
			if (y >= HEIGHT * 3 / 4)
				cb = cr = mid;
			else if (x >= bx && x < bx + 64 && y >= 64 && y < 128)
				cb = white[1], cr = white[2];
			else if (y % 16 == 0 || x % 32 == 0)
				cb = red[1], cr = red[2];
			put(row, 2 * (int)cx, m->bits, cb);
			put(row, 2 * (int)cx + 1, m->bits, cr);
		}
	}
	CVPixelBufferUnlockBaseAddress(pb, 0);
	return 0;
}

static void output_cb(void* refcon, void* frame_refcon, OSStatus status, VTEncodeInfoFlags flags,
                      CMSampleBufferRef sb)
{
	(void)frame_refcon;
	struct ctx* c = refcon;
	if (status != noErr)
	{
		c->errors++;
		c->last_err = status;
		return;
	}
	if (!sb || (flags & kVTEncodeInfo_FrameDropped))
	{
		c->dropped++;
		return;
	}
	c->frames_out++;

	Boolean sync = true;
	CFArrayRef att = CMSampleBufferGetSampleAttachmentsArray(sb, false);
	if (att && CFArrayGetCount(att) > 0)
	{
		CFDictionaryRef a = CFArrayGetValueAtIndex(att, 0);
		CFBooleanRef ns = NULL;
		if (CFDictionaryGetValueIfPresent(a, kCMSampleAttachmentKey_NotSync, (const void**)&ns) && ns &&
		    CFBooleanGetValue(ns))
			sync = false;
	}

	static const uint8_t sc[4] = { 0, 0, 0, 1 };
	int nal_len = 4;
	CMFormatDescriptionRef fmt = CMSampleBufferGetFormatDescription(sb);
	if (fmt)
	{
		size_t count = 0;
		int hl = 0;
		OSStatus st = CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(fmt, 0, NULL, NULL, &count, &hl);
		if (st == noErr)
		{
			if (hl > 0)
				nal_len = hl;
			for (size_t i = 0; sync && i < count; i++)
			{
				const uint8_t* p = NULL;
				size_t sz = 0;
				if (CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(fmt, i, &p, &sz, NULL, NULL) == noErr)
				{
					fwrite(sc, 1, 4, c->f);
					fwrite(p, 1, sz, c->f);
				}
			}
		}
		else
		{
			c->errors++;
			c->last_err = st;
		}
	}

	CMBlockBufferRef bb = CMSampleBufferGetDataBuffer(sb);
	if (!bb)
		return;
	size_t len = CMBlockBufferGetDataLength(bb);
	uint8_t* buf = malloc(len);
	if (!buf)
		return;
	OSStatus st = CMBlockBufferCopyDataBytes(bb, 0, len, buf);
	if (st != kCMBlockBufferNoErr)
	{
		c->errors++;
		c->last_err = st;
		free(buf);
		return;
	}
	size_t off = 0;
	while (off + (size_t)nal_len <= len)
	{
		size_t n = 0;
		for (int i = 0; i < nal_len; i++)
			n = (n << 8) | buf[off + (size_t)i];
		off += (size_t)nal_len;
		if (n > len - off)
			break;
		fwrite(sc, 1, 4, c->f);
		fwrite(buf + off, 1, n, c->f);
		off += n;
	}
	free(buf);
}

static CFNumberRef num(int32_t v)
{
	return CFNumberCreate(NULL, kCFNumberSInt32Type, &v);
}

static void set_prop(VTCompressionSessionRef s, const char* name, CFStringRef key, CFTypeRef value)
{
	OSStatus st = VTSessionSetProperty(s, key, value);
	if (st != noErr)
		printf("    set %s: OSStatus %d\n", name, (int)st);
}

static void run_case(const struct mode* m, int hw_allowed)
{
	const char* accel = hw_allowed ? "hw-allowed" : "sw-only";
	char path[64], pf[5], profname[128] = "(none)", encid[256] = "(none)", status[160] = "OK";
	snprintf(path, sizeof path, "vt-%s-%s.h265", m->name, hw_allowed ? "hw" : "sw");
	fourcc(m->pixfmt, pf);
	printf("== %s %s: pixel format '%s', %dx%d, %d frames -> %s\n", m->name, accel, pf, WIDTH, HEIGHT, FRAMES, path);

	/* the profile: the linked constants for Main/Main10, dlsym (then a plain string) for 4:4:4 */
	CFStringRef profile = NULL, owned_profile = NULL;
	if (!m->chroma444)
		profile = m->bits == 8 ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_HEVC_Main10_AutoLevel;
	else
	{
		CFStringRef sym = sym_string(m->profile_symbol);
		if (sym)
		{
			profile = sym;
			printf("    dlsym %s: found\n", m->profile_symbol);
		}
		else
		{
			owned_profile = CFStringCreateWithCString(NULL, m->profile_string, kCFStringEncodingUTF8);
			profile = owned_profile;
			printf("    dlsym %s: not found, trying the string \"%s\"\n", m->profile_symbol, m->profile_string);
		}
	}
	cfstring(profile, profname, sizeof profname);
	printf("    profile requested: %s\n", profname);

	CFMutableDictionaryRef spec = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks,
	                                                         &kCFTypeDictionaryValueCallBacks);
	CFDictionarySetValue(spec, kVTVideoEncoderSpecification_EnableHardwareAcceleratedVideoEncoder,
	                     hw_allowed ? kCFBooleanTrue : kCFBooleanFalse);
	CFDictionarySetValue(spec, kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder, kCFBooleanFalse);

	CFMutableDictionaryRef attrs = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks,
	                                                          &kCFTypeDictionaryValueCallBacks);
	CFNumberRef npf = num((int32_t)m->pixfmt), nw = num(WIDTH), nh = num(HEIGHT);
	CFDictionaryRef iosurface = CFDictionaryCreate(NULL, NULL, NULL, 0, &kCFTypeDictionaryKeyCallBacks,
	                                               &kCFTypeDictionaryValueCallBacks);
	CFDictionarySetValue(attrs, kCVPixelBufferPixelFormatTypeKey, npf);
	CFDictionarySetValue(attrs, kCVPixelBufferWidthKey, nw);
	CFDictionarySetValue(attrs, kCVPixelBufferHeightKey, nh);
	CFDictionarySetValue(attrs, kCVPixelBufferIOSurfacePropertiesKey, iosurface);
	CFRelease(npf);
	CFRelease(nw);
	CFRelease(nh);
	CFRelease(iosurface);

	struct ctx c = { 0 };
	VTCompressionSessionRef s = NULL;
	CVPixelBufferRef bufs[FRAMES] = { 0 };
	double fps = 0;
	int using_hw = -1;

	c.f = fopen(path, "wb");
	if (!c.f)
	{
		snprintf(status, sizeof status, "FAIL(cannot open %s)", path);
		goto done;
	}
	OSStatus st = VTCompressionSessionCreate(NULL, WIDTH, HEIGHT, kCMVideoCodecType_HEVC, spec, attrs, NULL,
	                                         output_cb, &c, &s);
	if (st != noErr || !s)
	{
		printf("    VTCompressionSessionCreate: OSStatus %d\n", (int)st);
		snprintf(status, sizeof status, "FAIL(VTCompressionSessionCreate OSStatus %d)", (int)st);
		s = NULL;
		goto done;
	}
	set_prop(s, "RealTime", kVTCompressionPropertyKey_RealTime, kCFBooleanTrue);
	set_prop(s, "AllowFrameReordering", kVTCompressionPropertyKey_AllowFrameReordering, kCFBooleanFalse);
	CFNumberRef nfps = num(FPS);
	set_prop(s, "ExpectedFrameRate", kVTCompressionPropertyKey_ExpectedFrameRate, nfps);
	CFRelease(nfps);
	OSStatus pst = VTSessionSetProperty(s, kVTCompressionPropertyKey_ProfileLevel, profile);
	printf("    set ProfileLevel %s: OSStatus %d\n", profname, (int)pst);
	if (pst != noErr)
		snprintf(status, sizeof status, "FAIL(ProfileLevel OSStatus %d)", (int)pst);
	set_prop(s, "ColorPrimaries", kVTCompressionPropertyKey_ColorPrimaries, kCVImageBufferColorPrimaries_ITU_R_709_2);
	set_prop(s, "TransferFunction", kVTCompressionPropertyKey_TransferFunction, kCVImageBufferTransferFunction_ITU_R_709_2);
	set_prop(s, "YCbCrMatrix", kVTCompressionPropertyKey_YCbCrMatrix, kCVImageBufferYCbCrMatrix_ITU_R_709_2);
	st = VTCompressionSessionPrepareToEncodeFrames(s);
	if (st != noErr)
		printf("    VTCompressionSessionPrepareToEncodeFrames: OSStatus %d\n", (int)st);

	CFTypeRef v = NULL;
	CFStringRef encid_key = sym_string("kVTCompressionPropertyKey_EncoderID");
	if (encid_key && VTSessionCopyProperty(s, encid_key, NULL, &v) == noErr && v)
	{
		if (CFGetTypeID(v) == CFStringGetTypeID())
			cfstring((CFStringRef)v, encid, sizeof encid);
		CFRelease(v);
	}
	v = NULL;
	if (VTSessionCopyProperty(s, kVTCompressionPropertyKey_UsingHardwareAcceleratedVideoEncoder, NULL, &v) == noErr && v)
	{
		if (CFGetTypeID(v) == CFBooleanGetTypeID())
			using_hw = CFBooleanGetValue((CFBooleanRef)v) ? 1 : 0;
		CFRelease(v);
	}
	v = NULL;
	if (VTSessionCopyProperty(s, kVTCompressionPropertyKey_ProfileLevel, NULL, &v) == noErr && v)
	{
		print_cf("    ProfileLevel reported: ", v);
		CFRelease(v);
	}
	printf("    encoder id: %s, using hardware: %s\n", encid, using_hw < 0 ? "(not given)" : (using_hw ? "yes" : "no"));

	/* the frames are filled before the clock starts: fps is the encoder's, not the pattern's */
	CVPixelBufferPoolRef pool = VTCompressionSessionGetPixelBufferPool(s); /* not owned */
	for (int i = 0; i < FRAMES; i++)
	{
		CVReturn cr = pool ? CVPixelBufferPoolCreatePixelBuffer(NULL, pool, &bufs[i]) : kCVReturnError;
		if (cr != kCVReturnSuccess)
			cr = CVPixelBufferCreate(NULL, WIDTH, HEIGHT, m->pixfmt, attrs, &bufs[i]);
		if (cr != kCVReturnSuccess || !bufs[i])
		{
			printf("    pixel buffer %d: CVReturn %d\n", i, (int)cr);
			snprintf(status, sizeof status, "FAIL(pixel buffer CVReturn %d)", (int)cr);
			goto done;
		}
		int fr = fill(bufs[i], m, i);
		if (fr != 0)
		{
			printf("    fill frame %d: %d (planes %zu)\n", i, fr, CVPixelBufferGetPlaneCount(bufs[i]));
			snprintf(status, sizeof status, "FAIL(fill %d)", fr);
			goto done;
		}
	}
	double t0 = now();
	for (int i = 0; i < FRAMES; i++)
	{
		st = VTCompressionSessionEncodeFrame(s, bufs[i], CMTimeMake(i, FPS), CMTimeMake(1, FPS), NULL, NULL, NULL);
		if (st != noErr)
		{
			printf("    VTCompressionSessionEncodeFrame %d: OSStatus %d\n", i, (int)st);
			c.errors++;
			c.last_err = st;
			break;
		}
	}
	st = VTCompressionSessionCompleteFrames(s, kCMTimeInvalid);
	double dt = now() - t0;
	if (st != noErr)
		printf("    VTCompressionSessionCompleteFrames: OSStatus %d\n", (int)st);
	fps = dt > 0 ? c.frames_out / dt : 0;
	printf("    frames out %d/%d, dropped %d, errors %d (last OSStatus %d), %.3f s, %.1f fps\n", c.frames_out,
	       FRAMES, c.dropped, c.errors, (int)c.last_err, dt, fps);
	if (strcmp(status, "OK") == 0 && (c.errors || c.frames_out != FRAMES))
		snprintf(status, sizeof status, "FAIL(frames %d/%d errors %d last OSStatus %d)", c.frames_out, FRAMES,
		         c.errors, (int)c.last_err);

done:
	for (int i = 0; i < FRAMES; i++)
		if (bufs[i])
			CVPixelBufferRelease(bufs[i]);
	if (s)
	{
		VTCompressionSessionInvalidate(s);
		CFRelease(s);
	}
	if (c.f)
		fclose(c.f);
	CFRelease(attrs);
	CFRelease(spec);
	if (owned_profile)
		CFRelease(owned_profile);
	printf("RESULT\t%s\t%s\t%s\t%s\t%s\t%.2f\t%s\n", m->name, accel, status, encid,
	       using_hw < 0 ? "-" : (using_hw ? "1" : "0"), fps, path);
	fflush(stdout);
}

int main(void)
{
	setvbuf(stdout, NULL, _IOLBF, 0);
	printf("hvc1 hardware decode: %s\n", VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC) ? "yes" : "no");
	list_encoders();
	for (size_t i = 0; i < sizeof modes / sizeof modes[0]; i++)
		for (int hw = 0; hw <= 1; hw++)
			run_case(&modes[i], hw);
	return 0;
}
