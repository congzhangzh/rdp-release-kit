/* clip-tool: the session's clipboard through ext_data_control_v1, for the KWin test bed's
 * clipboard checks (test/kwin-host/inside.sh). Nothing of it is shipped.
 *
 *   clip-tool copy <text>   the text becomes the selection; serves it until something else does
 *   clip-tool paste [mime]  prints the selection's text, or its data in that mime type (exit 1:
 *                           none, or not in that type)
 *   clip-tool types         prints the selection's mime types, one per line
 *
 * As a program of the session that is not the server: KWin 6.8 offers ext_data_control_v1 to
 * every program that is not sandboxed. */

#include <errno.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <wayland-client.h>

#include "ext-data-control-v1-client-protocol.h"

struct types
{
	char* mime[64];
	int count;
};

static struct ext_data_control_manager_v1* manager;
static struct wl_seat* seat;
static struct ext_data_control_offer_v1* selection;
static const char* text;
static int done;

static void offer_mime(void* data, struct ext_data_control_offer_v1* offer, const char* mime)
{
	(void)offer;
	struct types* t = data;
	if (t->count < 64)
		t->mime[t->count++] = strdup(mime);
}

static const struct ext_data_control_offer_v1_listener offer_listener = { .offer = offer_mime };

static void device_offer(void* data, struct ext_data_control_device_v1* device,
                         struct ext_data_control_offer_v1* offer)
{
	(void)data;
	(void)device;
	ext_data_control_offer_v1_add_listener(offer, &offer_listener, calloc(1, sizeof(struct types)));
}

static void device_selection(void* data, struct ext_data_control_device_v1* device,
                             struct ext_data_control_offer_v1* offer)
{
	(void)data;
	(void)device;
	selection = offer;
}

static void device_finished(void* data, struct ext_data_control_device_v1* device)
{
	(void)data;
	(void)device;
	done = 1;
}

static void device_primary(void* data, struct ext_data_control_device_v1* device,
                           struct ext_data_control_offer_v1* offer)
{
	(void)data;
	(void)device;
	(void)offer;
}

static const struct ext_data_control_device_v1_listener device_listener = {
	.data_offer = device_offer,
	.selection = device_selection,
	.finished = device_finished,
	.primary_selection = device_primary,
};

static void source_send(void* data, struct ext_data_control_source_v1* source, const char* mime,
                        int32_t fd)
{
	(void)data;
	(void)source;
	(void)mime;
	size_t left = strlen(text);
	const char* at = text;
	while (left > 0)
	{
		const ssize_t put = write(fd, at, left);
		if ((put < 0) && (errno == EINTR))
			continue;
		if (put <= 0)
			break;
		at += put;
		left -= (size_t)put;
	}
	close(fd);
}

static void source_cancelled(void* data, struct ext_data_control_source_v1* source)
{
	(void)data;
	(void)source;
	done = 1;
}

static const struct ext_data_control_source_v1_listener source_listener = {
	.send = source_send,
	.cancelled = source_cancelled,
};

static void global(void* data, struct wl_registry* registry, uint32_t name, const char* interface,
                   uint32_t version)
{
	(void)data;
	(void)version;
	if (strcmp(interface, ext_data_control_manager_v1_interface.name) == 0)
		manager = wl_registry_bind(registry, name, &ext_data_control_manager_v1_interface, 1);
	else if (!seat && (strcmp(interface, wl_seat_interface.name) == 0))
		seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
}

static void global_remove(void* data, struct wl_registry* registry, uint32_t name)
{
	(void)data;
	(void)registry;
	(void)name;
}

static const struct wl_registry_listener registry_listener = { .global = global,
	                                                           .global_remove = global_remove };

static int paste(struct wl_display* display, const char* only)
{
	static const char* const wanted[] = { "text/plain;charset=utf-8", "text/plain", "UTF8_STRING",
		                                  "STRING", "TEXT" };
	if (!selection)
		return 1;
	const struct types* t = ext_data_control_offer_v1_get_user_data(selection);
	const char* mime = NULL;
	for (int i = 0; only && !mime && (i < t->count); i++)
		if (strcmp(t->mime[i], only) == 0)
			mime = t->mime[i];
	for (size_t w = 0; !only && !mime && (w < sizeof(wanted) / sizeof(wanted[0])); w++)
		for (int i = 0; !mime && (i < t->count); i++)
			if (strcmp(t->mime[i], wanted[w]) == 0)
				mime = t->mime[i];
	if (!mime)
		return 1;
	int fds[2];
	if (pipe(fds) != 0)
		return 1;
	ext_data_control_offer_v1_receive(selection, mime, fds[1]);
	wl_display_flush(display);
	close(fds[1]);
	char buffer[4096];
	for (;;)
	{
		struct pollfd pfd = { .fd = fds[0], .events = POLLIN, .revents = 0 };
		if (poll(&pfd, 1, 10000) <= 0)
			return 1;
		const ssize_t got = read(fds[0], buffer, sizeof(buffer));
		if ((got < 0) && (errno == EINTR))
			continue;
		if (got < 0)
			return 1;
		if (got == 0)
			break;
		fwrite(buffer, 1, (size_t)got, stdout);
	}
	close(fds[0]);
	return 0;
}

int main(int argc, char** argv)
{
	if ((argc < 2) || ((strcmp(argv[1], "copy") == 0) && (argc < 3)))
	{
		fprintf(stderr, "usage: clip-tool copy <text> | paste [mime] | types\n");
		return 2;
	}
	struct wl_display* display = wl_display_connect(NULL);
	if (!display)
	{
		fprintf(stderr, "clip-tool: no Wayland display\n");
		return 2;
	}
	struct wl_registry* registry = wl_display_get_registry(display);
	wl_registry_add_listener(registry, &registry_listener, NULL);
	wl_display_roundtrip(display);
	if (!manager || !seat)
	{
		fprintf(stderr, "clip-tool: the compositor offers no ext_data_control_manager_v1\n");
		return 2;
	}
	struct ext_data_control_device_v1* device =
	    ext_data_control_manager_v1_get_data_device(manager, seat);
	ext_data_control_device_v1_add_listener(device, &device_listener, NULL);
	wl_display_roundtrip(display);
	wl_display_roundtrip(display);

	if (strcmp(argv[1], "paste") == 0)
		return paste(display, (argc > 2) ? argv[2] : NULL);
	if (strcmp(argv[1], "types") == 0)
	{
		const struct types* t = selection ? ext_data_control_offer_v1_get_user_data(selection) : NULL;
		for (int i = 0; t && (i < t->count); i++)
			printf("%s\n", t->mime[i]);
		return t ? 0 : 1;
	}
	if (strcmp(argv[1], "copy") != 0)
		return 2;
	text = argv[2];
	struct ext_data_control_source_v1* source =
	    ext_data_control_manager_v1_create_data_source(manager);
	ext_data_control_source_v1_add_listener(source, &source_listener, NULL);
	ext_data_control_source_v1_offer(source, "text/plain;charset=utf-8");
	ext_data_control_source_v1_offer(source, "text/plain");
	ext_data_control_source_v1_offer(source, "UTF8_STRING");
	ext_data_control_device_v1_set_selection(device, source);
	wl_display_roundtrip(display);
	printf("copied\n");
	fflush(stdout);
	while (!done && (wl_display_dispatch(display) >= 0))
	{
	}
	return 0;
}
