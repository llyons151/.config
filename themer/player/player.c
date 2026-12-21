/* Loops one video as the desktop background with as little memory as possible.
 * The video chip decodes each frame and turns it into plain RGB, and Hyprland shows that
 * same memory: no OpenGL, no copies through the processor.
 * usage: player _live VIDEO LOCK READY FOCUS_FLAG [RENDER_NODE]
 * Any failure exits non-zero; themer then uses its slower built-in player. */
#define _GNU_SOURCE
#include <drm_fourcc.h>
#include <errno.h>
#include <fcntl.h>
#include <glob.h>
#include <libavcodec/avcodec.h>
#include <libavfilter/avfilter.h>
#include <libavfilter/buffersink.h>
#include <libavfilter/buffersrc.h>
#include <libavformat/avformat.h>
#include <libavutil/hwcontext.h>
#include <libavutil/hwcontext_drm.h>
#include <malloc.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include "layer.h"
#include "dmabuf.h"
#include "viewporter.h"

#define DIE(...) do { fprintf(stderr, __VA_ARGS__); fputc('\n', stderr); exit(1); } while (0)
#define NS 1000000000LL

static struct wl_display *dpy;
static struct wl_compositor *comp;
static struct zwlr_layer_shell_v1 *shell;
static struct zwp_linux_dmabuf_v1 *dmabuf;
static struct wp_viewporter *viewporter;

struct out { struct wl_output *o; struct wl_surface *s; struct zwlr_layer_surface_v1 *l;
             struct wp_viewport *v; struct wl_callback *cb; int w, h, ok; };
static struct out outs[8];
static int nouts;

/* one per decoder surface; the frame is held until Hyprland lets go of it */
struct buf { void *id; struct wl_buffer *wl; AVFrame *held; };
static struct buf bufs[64];
static int nbufs;

static AVFormatContext *fmt;
static AVCodecContext *dec;
static AVFilterGraph *graph;
static AVFilterContext *in, *sink;
static int stream, vw, vh;

static long long now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * NS + t.tv_nsec; }

static void released(void *d, struct wl_buffer *b) { (void)b; av_frame_free(&((struct buf *)d)->held); }
static const struct wl_buffer_listener buf_l = { released };

static void drawn(void *d, struct wl_callback *cb, uint32_t t) { (void)t; wl_callback_destroy(cb); ((struct out *)d)->cb = NULL; }
static const struct wl_callback_listener cb_l = { drawn };

static void conf(void *d, struct zwlr_layer_surface_v1 *l, uint32_t serial, uint32_t w, uint32_t h) {
    struct out *o = d;
    zwlr_layer_surface_v1_ack_configure(l, serial);
    if (!w || !h) return;
    o->w = w; o->h = h; o->ok = 1;
    /* fill the screen and crop what sticks out */
    double sw = vw, sh = (double)vw * h / w;
    if (sh > vh) { sh = vh; sw = (double)vh * w / h; }
    wp_viewport_set_source(o->v, wl_fixed_from_double((vw - sw) / 2), wl_fixed_from_double((vh - sh) / 2),
                           wl_fixed_from_double(sw), wl_fixed_from_double(sh));
    wp_viewport_set_destination(o->v, w, h);
}
static void closed(void *d, struct zwlr_layer_surface_v1 *l) {
    struct out *o = d; (void)l;
    o->ok = 0;
    for (int i = 0; i < nouts; i++) if (outs[i].ok) return;
    exit(0);
}
static const struct zwlr_layer_surface_v1_listener layer_l = { conf, closed };

static void global(void *d, struct wl_registry *r, uint32_t n, const char *i, uint32_t v) {
    (void)d; (void)v;
    if (!strcmp(i, wl_compositor_interface.name)) comp = wl_registry_bind(r, n, &wl_compositor_interface, 4);
    else if (!strcmp(i, zwlr_layer_shell_v1_interface.name)) shell = wl_registry_bind(r, n, &zwlr_layer_shell_v1_interface, 1);
    else if (!strcmp(i, wp_viewporter_interface.name)) viewporter = wl_registry_bind(r, n, &wp_viewporter_interface, 1);
    else if (!strcmp(i, zwp_linux_dmabuf_v1_interface.name)) dmabuf = wl_registry_bind(r, n, &zwp_linux_dmabuf_v1_interface, 3);
    else if (!strcmp(i, wl_output_interface.name) && nouts < 8) outs[nouts++].o = wl_registry_bind(r, n, &wl_output_interface, 1);
}
static void gone(void *d, struct wl_registry *r, uint32_t n) { (void)d; (void)r; (void)n; }
static const struct wl_registry_listener reg_l = { global, gone };

static enum AVPixelFormat pick(AVCodecContext *c, const enum AVPixelFormat *f) {
    (void)c;
    for (; *f != AV_PIX_FMT_NONE; f++) if (*f == AV_PIX_FMT_VAAPI) return *f;
    return AV_PIX_FMT_NONE;
}

static void open_video(const char *path, const char *node) {
    const AVCodec *codec;
    if (avformat_open_input(&fmt, path, NULL, NULL) < 0 || avformat_find_stream_info(fmt, NULL) < 0) DIE("cannot open %s", path);
    if ((stream = av_find_best_stream(fmt, AVMEDIA_TYPE_VIDEO, -1, -1, &codec, 0)) < 0) DIE("no video");
    dec = avcodec_alloc_context3(codec);
    avcodec_parameters_to_context(dec, fmt->streams[stream]->codecpar);
    if (av_hwdevice_ctx_create(&dec->hw_device_ctx, AV_HWDEVICE_TYPE_VAAPI, node, NULL, 0) < 0) DIE("no video chip at %s", node ? node : "default");
    dec->get_format = pick;
    dec->thread_count = 1;
    dec->extra_hw_frames = 2;
    if (avcodec_open2(dec, codec, NULL) < 0) DIE("cannot decode");
    vw = dec->width; vh = dec->height;
}

/* next frame, starting over at the end */
static AVFrame *next(void) {
    AVFrame *f = av_frame_alloc();
    AVPacket *p = av_packet_alloc();
    for (int loops = 0;;) {
        int r = avcodec_receive_frame(dec, f);
        if (!r) break;
        if (r == AVERROR_EOF) {
            if (++loops > 1) DIE("empty video");
            avcodec_flush_buffers(dec);
            if (av_seek_frame(fmt, stream, 0, AVSEEK_FLAG_BACKWARD) < 0) DIE("cannot rewind");
        } else if (r != AVERROR(EAGAIN)) DIE("decode error %d", r);
        while ((r = av_read_frame(fmt, p)) >= 0 && p->stream_index != stream) av_packet_unref(p);
        if (avcodec_send_packet(dec, r < 0 ? NULL : p) < 0) DIE("decode error");
        av_packet_unref(p);
    }
    av_packet_free(&p);
    if (f->format != AV_PIX_FMT_VAAPI) DIE("not decoded on the video chip");
    return f;
}

/* the compositor would show the chip's own YUV layout as shades of red, so convert it, on the chip */
static AVFrame *rgb(AVFrame *f) {
    if (!graph) {
        AVFilterContext *conv;
        graph = avfilter_graph_alloc();
        graph->nb_threads = 1;
        in = avfilter_graph_alloc_filter(graph, avfilter_get_by_name("buffer"), "in");
        AVBufferSrcParameters *p = av_buffersrc_parameters_alloc();
        p->format = f->format; p->width = f->width; p->height = f->height; p->time_base = (AVRational){ 1, 1000 };
        p->hw_frames_ctx = f->hw_frames_ctx; p->color_space = f->colorspace; p->color_range = f->color_range;
        int r = av_buffersrc_parameters_set(in, p);
        av_free(p);
        if (r < 0 || avfilter_init_str(in, NULL) < 0
            || avfilter_graph_create_filter(&conv, avfilter_get_by_name("scale_vaapi"), "rgb", "format=bgr0:out_range=full", NULL, graph) < 0
            || avfilter_graph_create_filter(&sink, avfilter_get_by_name("buffersink"), "out", NULL, NULL, graph) < 0
            || avfilter_link(in, 0, conv, 0) || avfilter_link(conv, 0, sink, 0) || avfilter_graph_config(graph, NULL) < 0)
            DIE("the video chip cannot convert to RGB");
    }
    AVFrame *o = av_frame_alloc();
    if (av_buffersrc_add_frame(in, f) < 0 || av_buffersink_get_frame(sink, o) < 0) DIE("colour conversion failed");
    av_frame_free(&f);
    return o;
}

static struct buf *buffer(AVFrame *f) {
    void *id = f->data[3];
    for (int i = 0; i < nbufs; i++) if (bufs[i].id == id) return &bufs[i];
    if (nbufs == 64) DIE("too many surfaces");
    AVFrame *m = av_frame_alloc();
    m->format = AV_PIX_FMT_DRM_PRIME;
    if (av_hwframe_map(m, f, AV_HWFRAME_MAP_READ | AV_HWFRAME_MAP_DIRECT) < 0) DIE("cannot share frame");
    const AVDRMFrameDescriptor *d = (void *)m->data[0];
    struct zwp_linux_buffer_params_v1 *p = zwp_linux_dmabuf_v1_create_params(dmabuf);
    int n = 0;
    for (int i = 0; i < d->nb_layers; i++)
        for (int j = 0; j < d->layers[i].nb_planes; j++, n++) {
            const AVDRMPlaneDescriptor *q = &d->layers[i].planes[j];
            const AVDRMObjectDescriptor *o = &d->objects[q->object_index];
            zwp_linux_buffer_params_v1_add(p, o->fd, n, q->offset, q->pitch, o->format_modifier >> 32, o->format_modifier & 0xffffffff);
        }
    if (n < 1 || d->nb_layers != 1) DIE("unexpected frame layout");
    struct buf *b = &bufs[nbufs++];
    b->id = id;
    b->wl = zwp_linux_buffer_params_v1_create_immed(p, vw, vh, d->layers[0].format == DRM_FORMAT_ARGB8888 ? DRM_FORMAT_XRGB8888 : d->layers[0].format, 0);
    wl_buffer_add_listener(b->wl, &buf_l, b);
    zwp_linux_buffer_params_v1_destroy(p);
    wl_display_flush(dpy);  /* the fds are duplicated on send */
    av_frame_free(&m);
    return b;
}

static int ask(const char *cmd, char *out, size_t size) {
    struct sockaddr_un a = { .sun_family = AF_UNIX };
    snprintf(a.sun_path, sizeof a.sun_path, "%s/hypr/%s/.socket.sock", getenv("XDG_RUNTIME_DIR"), getenv("HYPRLAND_INSTANCE_SIGNATURE"));
    int s = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0), n = 0, r;
    struct timeval tv = { 1, 0 };
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv);
    if (connect(s, (void *)&a, sizeof a) || write(s, cmd, strlen(cmd)) < 0) { close(s); return -1; }
    while (n < (int)size - 1 && (r = read(s, out + n, size - 1 - n)) > 0) n += r;
    out[n] = 0;
    close(s);
    return n;
}
static int field(const char *json, const char *key) {
    const char *p = strstr(json, key);
    return p ? atoi(p + strlen(key)) : 0;
}

static int on_battery(void) {
    glob_t g;
    int mains = 0, plugged = 0;
    if (glob("/sys/class/power_supply/*/online", 0, NULL, &g)) return 0;
    for (size_t i = 0; i < g.gl_pathc; i++) {
        char t[300], v[16] = "";
        snprintf(t, sizeof t, "%.*stype", (int)strlen(g.gl_pathv[i]) - 6, g.gl_pathv[i]);
        FILE *f = fopen(t, "r");
        if (f) { if (!fgets(v, sizeof v, f)) v[0] = 0; fclose(f); }
        if (strcmp(v, "Mains\n")) continue;
        mains = 1;
        if ((f = fopen(g.gl_pathv[i], "r"))) { plugged |= fgetc(f) == '1'; fclose(f); }
    }
    globfree(&g);
    return mains && !plugged;
}

/* nobody can see it: screen off, or windows open in focus mode, on battery, or in real fullscreen */
static int resting(const char *focus) {
    static char j[65536];
    if (ask("j/monitors", j, sizeof j) < 0) exit(0);  /* Hyprland is gone */
    if (strstr(j, "\"dpmsStatus\": false") && !strstr(j, "\"dpmsStatus\": true")) return 1;
    if (ask("j/activeworkspace", j, sizeof j) < 0 || field(j, "\"windows\": ") == 0) return 0;
    if (!access(focus, F_OK) || on_battery()) return 1;
    return nouts == 1 && ask("j/activewindow", j, sizeof j) > 0 && field(j, "\"fullscreen\": ") >= 2;
}

/* start-up code and buffers are not needed again: hand them back */
static void slim(void) {
    malloc_trim(0);
    FILE *f = fopen("/proc/self/smaps", "r");
    char l[512], perm[8] = "", path[256] = "";
    unsigned long a = 0, b = 0, x, y, kb;
    if (!f) return;
    static struct { unsigned long a, b; } drop[1024];
    int n = 0;
    while (fgets(l, sizeof l, f)) {
        if (sscanf(l, "%lx-%lx %7s", &x, &y, perm) == 3) {
            a = x; b = y; path[0] = 0;
            sscanf(l, "%*s %*s %*s %*s %*s %255s", path);
        } else if (sscanf(l, "Anonymous: %lu", &kb) == 1 && !kb && n < 1024 && perm[1] != 'w' && !strncmp(path, "/usr/lib/", 9)) {
            drop[n].a = a; drop[n++].b = b;
        }
    }
    fclose(f);
    for (int i = 0; i < n; i++) madvise((void *)drop[i].a, drop[i].b - drop[i].a, MADV_DONTNEED);
}

int main(int c, char **v) {
    if (c < 6) DIE("usage: player _live VIDEO LOCK READY FOCUS_FLAG [RENDER_NODE]");
    mallopt(M_ARENA_MAX, 1);
    int lock = open(v[3], O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    if (lock < 0 || flock(lock, LOCK_EX | LOCK_NB)) DIE("already running");
    if (ftruncate(lock, 0) || dprintf(lock, "%d", getpid()) < 0) DIE("lock");
    av_log_set_level(AV_LOG_ERROR);
    if (c > 6) unsetenv("LIBVA_DRIVER_NAME");  /* it may name the other card's driver */
    open_video(v[2], c > 6 ? v[6] : NULL);

    if (!(dpy = wl_display_connect(NULL))) DIE("no display");
    wl_registry_add_listener(wl_display_get_registry(dpy), &reg_l, NULL);
    wl_display_roundtrip(dpy);
    if (!comp || !shell || !dmabuf || !viewporter || !nouts) DIE("the compositor lacks a needed feature");
    for (int i = 0; i < nouts; i++) {
        struct out *o = &outs[i];
        o->s = wl_compositor_create_surface(comp);
        o->v = wp_viewporter_get_viewport(viewporter, o->s);
        o->l = zwlr_layer_shell_v1_get_layer_surface(shell, o->s, o->o, ZWLR_LAYER_SHELL_V1_LAYER_BACKGROUND, "themer-live");
        zwlr_layer_surface_v1_set_anchor(o->l, 15);
        zwlr_layer_surface_v1_set_exclusive_zone(o->l, -1);
        zwlr_layer_surface_v1_add_listener(o->l, &layer_l, o);
        struct wl_region *none = wl_compositor_create_region(comp);
        wl_surface_set_input_region(o->s, none);
        wl_region_destroy(none);
        struct wl_region *all = wl_compositor_create_region(comp);
        wl_region_add(all, 0, 0, 1 << 20, 1 << 20);
        wl_surface_set_opaque_region(o->s, all);
        wl_region_destroy(all);
        wl_surface_commit(o->s);
    }
    wl_display_roundtrip(dpy);

    AVRational fr = av_guess_frame_rate(fmt, fmt->streams[stream], NULL);
    long long step = fr.num ? NS * fr.den / fr.num : NS / 30, due = now(), check = due + NS / 2;
    int frames = 0, rest = 0;
    for (;;) {
        long long t = now();
        if (t >= check) { rest = resting(v[5]); check = t + 700 * 1000000LL; }
        int waiting = 0;
        for (int i = 0; i < nouts; i++) waiting |= outs[i].ok && outs[i].cb != NULL;
        if (!rest && t >= due && !waiting) {
            AVFrame *f = rgb(next());
            struct buf *b = buffer(f);
            av_frame_free(&b->held);
            b->held = f;
            for (int i = 0; i < nouts; i++) {
                struct out *o = &outs[i];
                if (!o->ok) continue;
                wl_surface_attach(o->s, b->wl, 0, 0);
                wl_surface_damage_buffer(o->s, 0, 0, vw, vh);
                o->cb = wl_surface_frame(o->s);
                wl_callback_add_listener(o->cb, &cb_l, o);
                wl_surface_commit(o->s);
            }
            due = due + step < t ? t + step : due + step;
            if (++frames == 3) { int r = open(v[4], O_CREAT | O_WRONLY | O_CLOEXEC, 0644); if (r >= 0) close(r); }
            if (frames == 60) slim();
        }
        long long until = rest || waiting ? check : due < check ? due : check;
        long long ms = (until - now() + 999999) / 1000000;
        while (wl_display_prepare_read(dpy)) wl_display_dispatch_pending(dpy);
        wl_display_flush(dpy);
        struct pollfd p = { wl_display_get_fd(dpy), POLLIN, 0 };
        if (poll(&p, 1, ms < 0 ? 0 : (int)ms) > 0) { if (wl_display_read_events(dpy) < 0) break; }
        else wl_display_cancel_read(dpy);
        if (wl_display_dispatch_pending(dpy) < 0) break;
    }
    int e = wl_display_get_error(dpy);
    DIE("display closed (%d)", e);
}
