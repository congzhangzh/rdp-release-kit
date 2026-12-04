/* libva for the portable client's FFmpeg, loaded at run time: FFmpeg's VA-API code calls these
 * va* functions by name, and linking libva itself would keep the client from starting where
 * libva is not installed. Each one forwards to libva.so.2 (vaGetDisplayDRM to libva-drm.so.2),
 * opened once on the first call; without libva, vaGetDisplayDRM returns NULL and FFmpeg falls
 * back to software decoding. The list is the va* functions libavutil.a and libavcodec.a
 * reference (nm -u: 32 of them), prototypes from the build image's libva headers. */
#include <dlfcn.h>
#include <pthread.h>
#include <stddef.h>
#include <va/va.h>
#include <va/va_drm.h>

#define NOT_LOADED VA_STATUS_ERROR_UNIMPLEMENTED

/* X(library, return type, name, (parameters), (arguments), value without the function) */
#define VA_FUNCTIONS(X)                                                                          \
	X(va, VAStatus, vaInitialize, (VADisplay dpy, int* major, int* minor), (dpy, major, minor),     \
	  NOT_LOADED)                                                                                \
	X(va, VAStatus, vaTerminate, (VADisplay dpy), (dpy), NOT_LOADED)                               \
	X(va, const char*, vaErrorStr, (VAStatus status), (status), "libva is not installed")        \
	X(va, const char*, vaQueryVendorString, (VADisplay dpy), (dpy), NULL)                          \
	X(va, VAMessageCallback, vaSetErrorCallback,                                                 \
	  (VADisplay dpy, VAMessageCallback callback, void* user), (dpy, callback, user), NULL)       \
	X(va, VAMessageCallback, vaSetInfoCallback,                                                  \
	  (VADisplay dpy, VAMessageCallback callback, void* user), (dpy, callback, user), NULL)       \
	X(va, VAStatus, vaSetDriverName, (VADisplay dpy, char* name), (dpy, name), NOT_LOADED)         \
	X(va, int, vaMaxNumProfiles, (VADisplay dpy), (dpy), 0)                                        \
	X(va, int, vaMaxNumImageFormats, (VADisplay dpy), (dpy), 0)                                    \
	X(va, VAStatus, vaQueryConfigProfiles, (VADisplay dpy, VAProfile* list, int* n),              \
	  (dpy, list, n), NOT_LOADED)                                                                \
	X(va, VAStatus, vaQueryImageFormats, (VADisplay dpy, VAImageFormat* list, int* n),            \
	  (dpy, list, n), NOT_LOADED)                                                                \
	X(va, VAStatus, vaCreateConfig,                                                              \
	  (VADisplay dpy, VAProfile profile, VAEntrypoint entrypoint, VAConfigAttrib* attribs,         \
	   int n, VAConfigID* id),                                                                    \
	  (dpy, profile, entrypoint, attribs, n, id), NOT_LOADED)                                    \
	X(va, VAStatus, vaDestroyConfig, (VADisplay dpy, VAConfigID id), (dpy, id), NOT_LOADED)        \
	X(va, VAStatus, vaCreateContext,                                                             \
	  (VADisplay dpy, VAConfigID config, int width, int height, int flag, VASurfaceID* targets,     \
	   int n, VAContextID* id),                                                                   \
	  (dpy, config, width, height, flag, targets, n, id), NOT_LOADED)                            \
	X(va, VAStatus, vaDestroyContext, (VADisplay dpy, VAContextID id), (dpy, id), NOT_LOADED)      \
	X(va, VAStatus, vaCreateSurfaces,                                                            \
	  (VADisplay dpy, unsigned int format, unsigned int width, unsigned int height,                \
	   VASurfaceID* surfaces, unsigned int n, VASurfaceAttrib* attribs, unsigned int n_attribs),  \
	  (dpy, format, width, height, surfaces, n, attribs, n_attribs), NOT_LOADED)                 \
	X(va, VAStatus, vaDestroySurfaces, (VADisplay dpy, VASurfaceID* surfaces, int n),             \
	  (dpy, surfaces, n), NOT_LOADED)                                                            \
	X(va, VAStatus, vaQuerySurfaceAttributes,                                                    \
	  (VADisplay dpy, VAConfigID config, VASurfaceAttrib* attribs, unsigned int* n),               \
	  (dpy, config, attribs, n), NOT_LOADED)                                                     \
	X(va, VAStatus, vaCreateBuffer,                                                              \
	  (VADisplay dpy, VAContextID context, VABufferType type, unsigned int size, unsigned int n,  \
	   void* data, VABufferID* id),                                                               \
	  (dpy, context, type, size, n, data, id), NOT_LOADED)                                       \
	X(va, VAStatus, vaDestroyBuffer, (VADisplay dpy, VABufferID id), (dpy, id), NOT_LOADED)        \
	/* libva before 2.21 (Debian 12, Ubuntu 22.04) has no vaMapBuffer2: what libva 2.21 does     \
	 * for a driver without it, vaMapBuffer */                                                    \
	X(va, VAStatus, vaMapBuffer2, (VADisplay dpy, VABufferID id, void** data, uint32_t flags),     \
	  (dpy, id, data, flags), map_buffer ? map_buffer(dpy, id, data) : NOT_LOADED)               \
	X(va, VAStatus, vaUnmapBuffer, (VADisplay dpy, VABufferID id), (dpy, id), NOT_LOADED)          \
	X(va, VAStatus, vaBeginPicture, (VADisplay dpy, VAContextID context, VASurfaceID target),     \
	  (dpy, context, target), NOT_LOADED)                                                        \
	X(va, VAStatus, vaRenderPicture,                                                             \
	  (VADisplay dpy, VAContextID context, VABufferID* buffers, int n), (dpy, context, buffers, n), \
	  NOT_LOADED)                                                                                \
	X(va, VAStatus, vaEndPicture, (VADisplay dpy, VAContextID context), (dpy, context),            \
	  NOT_LOADED)                                                                                \
	X(va, VAStatus, vaSyncSurface, (VADisplay dpy, VASurfaceID surface), (dpy, surface),           \
	  NOT_LOADED)                                                                                \
	X(va, VAStatus, vaCreateImage,                                                               \
	  (VADisplay dpy, VAImageFormat* format, int width, int height, VAImage* image),               \
	  (dpy, format, width, height, image), NOT_LOADED)                                           \
	X(va, VAStatus, vaDestroyImage, (VADisplay dpy, VAImageID image), (dpy, image), NOT_LOADED)    \
	X(va, VAStatus, vaDeriveImage, (VADisplay dpy, VASurfaceID surface, VAImage* image),          \
	  (dpy, surface, image), NOT_LOADED)                                                         \
	X(va, VAStatus, vaGetImage,                                                                  \
	  (VADisplay dpy, VASurfaceID surface, int x, int y, unsigned int width, unsigned int height, \
	   VAImageID image),                                                                          \
	  (dpy, surface, x, y, width, height, image), NOT_LOADED)                                    \
	X(va, VAStatus, vaPutImage,                                                                  \
	  (VADisplay dpy, VASurfaceID surface, VAImageID image, int src_x, int src_y,                 \
	   unsigned int src_width, unsigned int src_height, int dest_x, int dest_y,                   \
	   unsigned int dest_width, unsigned int dest_height),                                        \
	  (dpy, surface, image, src_x, src_y, src_width, src_height, dest_x, dest_y, dest_width,      \
	   dest_height),                                                                              \
	  NOT_LOADED)                                                                                \
	X(va_drm, VADisplay, vaGetDisplayDRM, (int fd), (fd), NULL)

#define POINTER(lib, ret, name, params, args, missing) ret(*name) params;
static struct
{
	VA_FUNCTIONS(POINTER)
} real;

/* vaMapBuffer2's stand-in in an older libva; FFmpeg itself does not call vaMapBuffer */
static VAStatus (*map_buffer)(VADisplay dpy, VABufferID id, void** data);
static pthread_once_t once = PTHREAD_ONCE_INIT;

static void load(void)
{
	void* va = dlopen("libva.so.2", RTLD_NOW | RTLD_LOCAL);
	void* va_drm = va ? dlopen("libva-drm.so.2", RTLD_NOW | RTLD_LOCAL) : NULL;
#define RESOLVE(lib, ret, name, params, args, missing) \
	if (lib)                                           \
		*(void**)&real.name = dlsym(lib, #name);
	VA_FUNCTIONS(RESOLVE)
	if (va)
		*(void**)&map_buffer = dlsym(va, "vaMapBuffer");
}

#define FORWARD(lib, ret, name, params, args, missing)     \
	ret name params                                        \
	{                                                      \
		pthread_once(&once, load);                         \
		return real.name ? real.name args : (missing);     \
	}
VA_FUNCTIONS(FORWARD)
