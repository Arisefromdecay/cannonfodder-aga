/*
 * FodderAGA - Cannon Fodder AGA: converts the PC-DOS data (CF_ENG.DAT, PC-CD
 * or GOG version) into the files of the AGA WHDLoad slave. AmigaOS port of
 * tools/fodder_pc2aga.py (--agb --title --photos --hill --play --words);
 * both produce identical files.
 *
 *   FodderAGA <CF_ENG.DAT> <amiga data dir> <output dir> [parts...]
 *
 * parts: agb title photos hill play words (default: all)
 * The amiga data dir is the data directory of the WHDLoad installation of
 * Cannon Fodder (en1): hills.lbm, <terrain>play.lbm, <terrain>copt.lbm.
 *
 * ANSI C (stdio only), any 68000 Amiga. Built with vbcc (+aos68k).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned long u32;

static const char *outdir, *amigadir;

static void die(const char *m, const char *a)
{
	printf("FodderAGA: %s%s\n", m, a ? a : "");
	exit(20);
}

static void *xalloc(u32 n)
{
	void *p = calloc(1, n ? n : 1);
	if (!p)
		die("not enough memory", 0);
	return p;
}

static void path(char *buf, const char *dir, const char *name)
{
	size_t l = strlen(dir);
	strcpy(buf, dir);
	if (l && dir[l - 1] != ':' && dir[l - 1] != '/')
		strcat(buf, "/");
	strcat(buf, name);
}

/* whole file -> buffer (8 zero bytes appended), NULL if missing */
static u8 *load(const char *fn, u32 *size)
{
	FILE *f = fopen(fn, "rb");
	long n;
	u8 *d;
	if (!f)
		return 0;
	fseek(f, 0, SEEK_END);
	n = ftell(f);
	fseek(f, 0, SEEK_SET);
	d = xalloc(n + 8);
	if (fread(d, 1, n, f) != (size_t)n)
		die("read error: ", fn);
	fclose(f);
	*size = n;
	return d;
}

static FILE *create(const char *name)
{
	static char fn[512];
	FILE *f;
	path(fn, outdir, name);
	f = fopen(fn, "wb");
	if (!f)
		die("cannot write ", fn);
	return f;
}

static void put(FILE *f, const void *d, u32 n)
{
	if (fwrite(d, 1, n, f) != n)
		die("write error", 0);
}

static void putword(FILE *f, u16 v)
{
	u8 b[2];
	b[0] = v >> 8;
	b[1] = (u8)v;
	put(f, b, 2);
}

static int stricmp_(const char *a, const char *b)
{
	int ca, cb;
	do {
		ca = *a++;
		cb = *b++;
		if (ca >= 'a' && ca <= 'z') ca -= 32;
		if (cb >= 'a' && cb <= 'z') cb -= 32;
	} while (ca && ca == cb);
	return ca - cb;
}

/* VGA 6 bit -> 8 bit, and -> 4 bit (rounded) */
#define V8(v) ((v) * 255 / 63)
#define V4(v) (((v) * 30 + 63) / 126)

/*------------------------------------------------------------- LZHUF ----*/
/* LZHUF (Okumura/Yoshizaki 1988): 4 bytes length (LE), LZSS N=4096 F=60 +
   adaptive Huffman */
#define LZ_N 4096
#define LZ_F 60
#define LZ_TH 2
#define N_CHAR (256 - LZ_TH + LZ_F)
#define LZ_T (N_CHAR * 2 - 1)
#define LZ_R (LZ_T - 1)
#define MAX_FREQ 0x8000

static u8 d_code[256], d_len[256];
static u32 freq[LZ_T + 1];
static int prnt[LZ_T + N_CHAR], son[LZ_T];
static const u8 *lz_src;
static u32 lz_pos, lz_n;
static int lz_buf, lz_bits;

static void lz_tables(void)
{
	int i, j, k = 0;
	static const int cnt[] = { 32, 16, 16, 16, 8, 8, 8, 8, 8, 8, 8, 8 };
	for (i = 0; i < 12; i++)
		for (j = 0; j < cnt[i]; j++)
			d_code[k++] = i;
	for (i = 0x0c; i < 0x18; i++)
		for (j = 0; j < 4; j++)
			d_code[k++] = i;
	for (i = 0x18; i < 0x30; i++)
		for (j = 0; j < 2; j++)
			d_code[k++] = i;
	for (i = 0x30; i < 0x40; i++)
		d_code[k++] = i;
	k = 0;
	for (i = 0; i < 32; i++) d_len[k++] = 3;
	for (i = 0; i < 48; i++) d_len[k++] = 4;
	for (i = 0; i < 64; i++) d_len[k++] = 5;
	for (i = 0; i < 48; i++) d_len[k++] = 6;
	for (i = 0; i < 48; i++) d_len[k++] = 7;
	for (i = 0; i < 16; i++) d_len[k++] = 8;
}

static int getbit(void)
{
	if (!lz_bits) {
		lz_buf = lz_pos < lz_n ? lz_src[lz_pos] : 0;
		lz_pos++;
		lz_bits = 8;
	}
	lz_bits--;
	return (lz_buf >> lz_bits) & 1;
}

static int getbyte(void)
{
	int i, v = 0;
	for (i = 0; i < 8; i++)
		v = (v << 1) | getbit();
	return v;
}

static void reconst(void)
{
	int i, j, k;
	u32 f;
	j = 0;
	for (i = 0; i < LZ_T; i++)
		if (son[i] >= LZ_T) {
			freq[j] = (freq[i] + 1) / 2;
			son[j] = son[i];
			j++;
		}
	for (i = 0, j = N_CHAR; j < LZ_T; i += 2, j++) {
		f = freq[j] = freq[i] + freq[i + 1];
		for (k = j - 1; f < freq[k]; k--)
			;
		k++;
		memmove(&freq[k + 1], &freq[k], (j - k) * sizeof(freq[0]));
		freq[k] = f;
		memmove(&son[k + 1], &son[k], (j - k) * sizeof(son[0]));
		son[k] = i;
	}
	for (i = 0; i < LZ_T; i++) {
		k = son[i];
		if (k >= LZ_T)
			prnt[k] = i;
		else
			prnt[k] = prnt[k + 1] = i;
	}
}

static void update(int c)
{
	int i, j, l;
	u32 k;
	if (freq[LZ_R] == MAX_FREQ)
		reconst();
	c = prnt[c + LZ_T];
	do {
		k = ++freq[c];
		l = c + 1;
		if (k > freq[l]) {
			while (k > freq[l + 1])
				l++;
			freq[c] = freq[l];
			freq[l] = k;
			i = son[c];
			prnt[i] = l;
			if (i < LZ_T)
				prnt[i + 1] = l;
			j = son[l];
			son[l] = i;
			prnt[j] = c;
			if (j < LZ_T)
				prnt[j + 1] = c;
			son[c] = j;
			c = l;
		}
		c = prnt[c];
	} while (c);
}

static u8 *lzhuf(const u8 *src, u32 n, u32 *outsize)
{
	static u8 text[LZ_N + LZ_F - 1];
	u32 size = src[0] | src[1] << 8 | (u32)src[2] << 16 | (u32)src[3] << 24, o = 0;
	u8 *out = xalloc(size);
	int i, j, k, c, r;
	lz_src = src;
	lz_pos = 4;
	lz_n = n;
	lz_bits = 0;
	for (i = 0; i < N_CHAR; i++) {
		freq[i] = 1;
		son[i] = i + LZ_T;
		prnt[i + LZ_T] = i;
	}
	for (i = 0, j = N_CHAR; j <= LZ_R; i += 2, j++) {
		freq[j] = freq[i] + freq[i + 1];
		son[j] = i;
		prnt[i] = prnt[i + 1] = j;
	}
	freq[LZ_T] = 0xffff;
	prnt[LZ_R] = 0;
	memset(text, ' ', sizeof(text));
	r = LZ_N - LZ_F;
	while (o < size) {
		c = son[LZ_R];
		while (c < LZ_T)
			c = son[c + getbit()];
		c -= LZ_T;
		update(c);
		if (c < 256) {
			out[o++] = c;
			text[r] = c;
			r = (r + 1) & (LZ_N - 1);
		} else {
			int pos;
			i = getbyte();
			pos = d_code[i] << 6;
			j = d_len[i] - 2;
			while (j--)
				i = (i << 1) | getbit();
			pos |= i & 0x3f;
			i = (r - pos - 1) & (LZ_N - 1);
			j = c - 255 + LZ_TH;
			for (k = 0; k < j; k++) {
				c = text[(i + k) & (LZ_N - 1)];
				if (o < size)
					out[o++] = c;
				text[r] = c;
				r = (r + 1) & (LZ_N - 1);
			}
		}
	}
	*outsize = size;
	return out;
}

/*----------------------------------------------------------- archive ----*/
static u8 *arc;
static u32 arcsize;

/* file of CF_ENG.DAT -> unpacked buffer */
static u8 *pcread(const char *name, u32 *size)
{
	u32 hdr = arc[0] | arc[1] << 8 | (u32)arc[2] << 16 | (u32)arc[3] << 24, o = 4;
	char nm[64];
	while (o < hdr) {
		int n = arc[o];
		u32 off, sz;
		memcpy(nm, arc + o + 1, n);
		nm[n] = 0;
		off = arc[o + 1 + n] | arc[o + 2 + n] << 8 | (u32)arc[o + 3 + n] << 16 | (u32)arc[o + 4 + n] << 24;
		sz = arc[o + 5 + n] | arc[o + 6 + n] << 8 | (u32)arc[o + 7 + n] << 16 | (u32)arc[o + 8 + n] << 24;
		if (!stricmp_(nm, name))
			return lzhuf(arc + off, sz, size);
		o += 9 + n;
	}
	die("missing in CF_ENG.DAT: ", name);
	return 0;
}

/*--------------------------------------------------------------- RNC ----*/
/* RNC ProPack method 1 ('dernc') */
static const u8 *rb_d;
static u32 rb_p, rb_buf;
static int rb_cnt;

static u32 lword(u32 p)
{
	return rb_d[p] | rb_d[p + 1] << 8 | (u32)rb_d[p + 2] << 16 | (u32)rb_d[p + 3] << 24;
}

static void advance(int n)
{
	rb_buf >>= n;
	rb_cnt -= n;
	if (rb_cnt < 16) {
		rb_p += 2;
		rb_buf |= lword(rb_p) << rb_cnt;
		rb_cnt += 16;
	}
}

static u32 rbread(u32 mask, int n)
{
	u32 v = rb_buf & mask;
	advance(n);
	return v;
}

static void rbfix(void)
{
	rb_cnt -= 16;
	rb_buf &= (1UL << rb_cnt) - 1;
	rb_buf |= lword(rb_p) << rb_cnt;
	rb_cnt += 16;
}

struct huf { int n; u32 code[32]; int len[32], val[32]; };

static void huftable(struct huf *t)
{
	static int lens[32];
	int num = rbread(0x1f, 5), i, j;
	u32 code = 0, x, m;
	t->n = 0;
	if (!num)
		return;
	for (i = 0; i < num; i++)
		lens[i] = rbread(0x0f, 4);
	for (i = 1; i <= 16; i++) {
		for (j = 0; j < num; j++)
			if (lens[j] == i) {
				int b;
				x = code;
				m = 0;
				for (b = 0; b < i; b++) {
					m = (m << 1) | (x & 1);
					x >>= 1;
				}
				t->code[t->n] = m;
				t->len[t->n] = i;
				t->val[t->n] = j;
				t->n++;
				code++;
			}
		code <<= 1;
	}
}

static u32 hufget(struct huf *t)
{
	int i;
	for (i = 0; i < t->n; i++)
		if ((rb_buf & ((1UL << t->len[i]) - 1)) == t->code[i]) {
			int v = t->val[i];
			advance(t->len[i]);
			if (v >= 2)
				return (1UL << (v - 1)) | rbread((1UL << (v - 1)) - 1, v - 1);
			return v;
		}
	die("RNC: bad Huffman code", 0);
	return 0;
}

static u8 *rnc(const u8 *d, u32 *outsize)
{
	u32 size = (u32)d[4] << 24 | (u32)d[5] << 16 | d[6] << 8 | d[7], o = 0;
	u8 *out = xalloc(size + 1);
	static struct huf raw, dist, len;
	rb_d = d;
	rb_p = 18;
	rb_buf = lword(18);
	rb_cnt = 16;
	advance(2);
	while (o < size) {
		long count;
		huftable(&raw);
		huftable(&dist);
		huftable(&len);
		count = rbread(0xffff, 16);
		for (;;) {
			u32 n = hufget(&raw), pos;
			if (n) {
				while (n--) {
					if (o < size)
						out[o] = rb_d[rb_p];
					o++;
					rb_p++;
				}
				rbfix();
			}
			if (--count <= 0)
				break;
			pos = hufget(&dist) + 1;
			n = hufget(&len) + 2;
			while (n--) {
				if (o < size)
					out[o] = out[o - pos];
				o++;
			}
		}
	}
	*outsize = size;
	return out;
}

/*-------------------------------------------------------------- ILBM ----*/
struct pic { int w, h; u8 *px; u8 cmap[768]; };

static int ilbm(const char *name, struct pic *pic)
{
	static char fn[512];
	u32 n, o = 12, len, bl = 0, i, rb, y, x;
	u8 *d, *raw, *body = 0, *un = 0;
	int npl = 0, comp = 0, p;
	path(fn, amigadir, name);
	d = load(fn, &n);
	if (!d)
		return 0;
	if (!memcmp(d, "RNC", 3)) {
		un = rnc(d, &n);
		free(d);
		d = un;
	}
	memset(pic->cmap, 0, 768);
	while (o + 8 <= n) {
		len = (u32)d[o + 4] << 24 | (u32)d[o + 5] << 16 | d[o + 6] << 8 | d[o + 7];
		if (!memcmp(d + o, "BMHD", 4)) {
			pic->w = d[o + 8] << 8 | d[o + 9];
			pic->h = d[o + 10] << 8 | d[o + 11];
			npl = d[o + 16];
			comp = d[o + 18];
		} else if (!memcmp(d + o, "CMAP", 4))
			memcpy(pic->cmap, d + o + 8, len < 768 ? len : 768);
		else if (!memcmp(d + o, "BODY", 4)) {
			body = d + o + 8;
			bl = len;
		}
		o += 8 + len + (len & 1);
	}
	if (!body)
		die("no BODY: ", name);
	rb = ((pic->w + 15) / 16) * 2;
	raw = xalloc(rb * npl * pic->h + 256);
	if (comp == 1) {
		u32 r = 0, lim = rb * npl * pic->h + 128;
		i = 0;
		while (i < bl && r < lim) {
			int c = body[i++];
			if (c < 128) {
				memcpy(raw + r, body + i, c + 1);
				r += c + 1;
				i += c + 1;
			} else if (c > 128) {
				memset(raw + r, body[i], 257 - c);
				r += 257 - c;
				i++;
			}
		}
	} else
		memcpy(raw, body, bl < rb * npl * pic->h ? bl : rb * npl * pic->h);
	pic->px = xalloc((u32)pic->w * pic->h);
	for (y = 0; y < (u32)pic->h; y++)
		for (p = 0; p < npl; p++) {
			u8 *row = raw + (y * npl + p) * rb;
			for (x = 0; x < (u32)pic->w; x++)
				if (row[x >> 3] >> (7 - (x & 7)) & 1)
					pic->px[y * pic->w + x] |= 1 << p;
		}
	free(raw);
	free(d);
	return 1;
}

/*------------------------------------------------------------ helpers ---*/
/* VGA mode X (4 blocks, block p = pixels x = 4i+p) -> linear, 320 wide */
static u8 *modex(const u8 *t, u32 len, int *rows)
{
	u32 q = len / 4, y, i;
	int p, r = len / 320;
	u8 *img = xalloc(320 * r);
	for (p = 0; p < 4; p++)
		for (y = 0; y < (u32)r; y++)
			for (i = 0; i < 80; i++)
				img[y * 320 + p + 4 * i] = t[p * q + y * 80 + i];
	*rows = r;
	return img;
}

/* chunky w x h -> planes 0..np-1 (each pl bytes, rows of w/8 bytes, from row y0) */
static void toplanes(const u8 *idx, int w, int h, int np, u8 **planes, int y0)
{
	int y, xb, p, i, bw = w / 8;
	for (y = 0; y < h; y++)
		for (xb = 0; xb < bw; xb++)
			for (p = 0; p < np; p++) {
				int v = 0;
				for (i = 0; i < 8; i++)
					if (idx[y * w + xb * 8 + i] >> p & 1)
						v |= 0x80 >> i;
				planes[p][(y + y0) * bw + xb] = v;
			}
}

/*---------------------------------------------------------------- agb ---*/
#define AGB_COLOURS 96

static void tile_planemajor(const u8 *t, u8 *out)
{
	int p, y, x;
	for (p = 0; p < 8; p++)
		for (y = 0; y < 16; y++) {
			int w = 0;
			for (x = 0; x < 16; x++)
				if (t[y * 16 + x] >> p & 1)
					w |= 0x8000 >> x;
			out[(p * 16 + y) * 2] = w >> 8;
			out[(p * 16 + y) * 2 + 1] = (u8)w;
		}
}

static void do_agb(void)
{
	static const char *ter[] = { "DES", "ICE", "INT", "JUN", "MOR" };
	static char names[8][16], fn[32];
	u32 hdr = arc[0] | arc[1] << 8 | (u32)arc[2] << 16 | (u32)arc[3] << 24, o, sz;
	int t, nb, i, j;
	for (t = 0; t < 5; t++) {
		static u8 rgb[AGB_COLOURS * 3], pal[768];
		u8 *sheets[8];
		int nrgb = 0, ntiles[8];
		/* the terrain's BLKs, sorted */
		nb = 0;
		for (o = 4; o < hdr; o += 9 + arc[o]) {
			int n = arc[o];
			char nm[64];
			memcpy(nm, arc + o + 1, n);
			nm[n] = 0;
			for (i = 0; nm[i]; i++)
				if (nm[i] >= 'a' && nm[i] <= 'z') nm[i] -= 32;
			if (n > 4 && !strcmp(nm + n - 4, ".BLK") && !strncmp(nm, ter[t], 3) && nb < 8)
				strcpy(names[nb++], nm);
		}
		for (i = 1; i < nb; i++)
			for (j = i; j > 0 && strcmp(names[j - 1], names[j]) > 0; j--) {
				char tmp[16];
				strcpy(tmp, names[j]);
				strcpy(names[j], names[j - 1]);
				strcpy(names[j - 1], tmp);
			}
		memset(pal, 0, 768);
		for (i = 0; i < nb; i++) {
			static u8 used[256], remap[256];
			u8 *blk = pcread(names[i], &sz);
			int n = strstr(names[i], "BASE") ? 240 : 160, c, k;
			ntiles[i] = n;
			sheets[i] = xalloc(256 * n);
			for (k = 0; k < n; k++) {
				int tx = (k % 20) * 16, ty = (k / 20) * 16, y;
				if (ty + 16 > 200)
					continue;
				for (y = 0; y < 16; y++)
					memcpy(sheets[i] + k * 256 + y * 16, blk + (ty + y) * 320 + tx, 16);
			}
			memset(used, 0, 256);
			for (k = 0; k < 256 * n; k++)
				used[sheets[i][k]] = 1;
			for (c = 0; c < 256; c++) {
				u8 *v = blk + 64000 + c * 3;
				if (!used[c])
					continue;
				for (k = 0; k < nrgb; k++)
					if (!memcmp(rgb + k * 3, v, 3))
						break;
				if (k == nrgb) {
					if (nrgb >= AGB_COLOURS)
						die("too many tile colours: ", ter[t]);
					memcpy(rgb + k * 3, v, 3);
					pal[k * 3] = V8(v[0]);
					pal[k * 3 + 1] = V8(v[1]);
					pal[k * 3 + 2] = V8(v[2]);
					nrgb++;
				}
				remap[c] = k;
			}
			for (k = 0; k < 256 * n; k++)
				sheets[i][k] = remap[sheets[i][k]];
			free(blk);
		}
		for (i = 0; i < nb; i++) {
			FILE *f;
			static u8 tb[256];
			int k;
			for (k = 0; names[i][k] != '.'; k++)
				fn[k] = names[i][k] >= 'A' && names[i][k] <= 'Z' ? names[i][k] + 32 : names[i][k];
			strcpy(fn + k, ".agb");
			f = create(fn);
			for (k = 0; k < ntiles[i]; k++) {
				tile_planemajor(sheets[i] + k * 256, tb);
				put(f, tb, 256);
			}
			if (ntiles[i] == 240)
				put(f, pal, 768);
			fclose(f);
			free(sheets[i]);
			printf("%s: %d tiles\n", fn, ntiles[i]);
		}
	}
}

/*-------------------------------------------------------------- title ---*/
#define PLANE 0x2828

static void write8(const char *name, u8 *idx, int y0, int h, u32 plane, const u8 *pal)
{
	u8 *pl[8];
	FILE *f;
	int p;
	for (p = 0; p < 8; p++)
		pl[p] = xalloc(plane);
	toplanes(idx, 320, h, 8, pl, y0);
	f = create(name);
	for (p = 0; p < 8; p++) {
		put(f, pl[p], plane);
		free(pl[p]);
	}
	if (pal)
		put(f, pal, 768);
	fclose(f);
}

static void do_title(void)
{
	u32 sz;
	int rows, i;
	static u8 pal[768];
	u8 *t = pcread("CFTITLE.DAT", &sz), *img = modex(t, 64000, &rows);
	for (i = 0; i < 768; i++)
		pal[i] = V8(t[64000 + i]);
	write8("CFTITLE.AGA", img, 28, 200, PLANE, pal);
	printf("CFTITLE.AGA\n");
	free(img);
	free(t);
}

/*------------------------------------------------------------- photos ---*/
static const int photo_rows[8][4] = {
	{ 1, 171, 0, 199 }, { 1, 130, 0, 151 }, { 7, 136, 8, 159 }, { 7, 129, 8, 150 },
	{ 7, 137, 8, 159 }, { 7, 137, 8, 159 }, { 7, 137, 8, 159 }, { 0, 158, 0, 183 } };

static void do_photos(void)
{
	int n;
	for (n = 1; n <= 8; n++) {
		char nm[16];
		u32 sz;
		int rows, pt = photo_rows[n - 1][0], pb = photo_rows[n - 1][1];
		int at = photo_rows[n - 1][2], ab = photo_rows[n - 1][3];
		int sh = pb - pt + 1, dh = ab - at + 1, d2 = 2 * dh, j, x, y, xb, i, p;
		u8 *t, *img, *grey, *px, *pl[8];
		FILE *f;
		sprintf(nm, "%d.DAT", n);
		t = pcread(nm, &sz);
		img = modex(t, 64000, &rows);
		grey = xalloc(320 * sh);
		for (i = 0; i < 320 * sh; i++)
			grey[i] = V8(t[64000 + img[pt * 320 + i] * 3]);
		px = xalloc(320 * 257);
		for (j = 0; j < dh; j++) {
			long num = (long)(2 * j + 1) * sh - dh;
			int y0, y1, fr;
			if (num < 0)
				num = 0;
			y0 = num / d2;
			fr = num % d2;
			y1 = y0 + 1 < sh ? y0 + 1 : y0;
			for (x = 0; x < 320; x++)
				px[(at + j) * 320 + x] = ((long)grey[y0 * 320 + x] * (d2 - fr) + (long)grey[y1 * 320 + x] * fr + dh) / d2;
		}
		for (p = 0; p < 8; p++)
			pl[p] = xalloc(PLANE);
		for (y = 0; y < 257; y++)
			for (xb = 0; xb < 40; xb++)
				for (i = 0; i < 8; i++) {
					int g = (px[y * 320 + xb * 8 + i] * 63 + 127) / 255, bit = 0x80 >> i;
					if (!g)
						continue;
					for (p = 0; p < 6; p++)
						if (g >> p & 1)
							pl[p][y * 40 + xb] |= bit;
					pl[7][y * 40 + xb] |= bit;
				}
		sprintf(nm, "%d.agp", n);
		f = create(nm);
		for (p = 0; p < 8; p++) {
			put(f, pl[p], PLANE);
			free(pl[p]);
		}
		fclose(f);
		free(px);
		free(grey);
		free(img);
		free(t);
	}
	printf("1.agp .. 8.agp\n");
}

/*--------------------------------------------------------------- hill ---*/
static void do_hill(void)
{
	static const int pieces[3][6] = {	/* x0 y0 x1 y1 <- hill x y */
		{ 272, 14, 288, 27, 303, 63 }, { 288, 13, 320, 29, 276, 88 },
		{ 288, 213, 318, 243, 288, 125 } };
	static struct pic am;
	static int remap[256], slots[80];
	static u8 pal[768];
	int nrem = 1, ns = 0, i, x, y, w;
	u8 *idx, *hd;
	u32 sz;
	if (!ilbm("hills.lbm", &am))
		die("missing in the amiga data: ", "hills.lbm");
	w = am.w;
	idx = xalloc((u32)w * am.h);
	memcpy(idx, am.px, (u32)w * am.h);
	hd = pcread("HILL.DAT", &sz);
	for (i = 16; i < 96; i++)
		if (i & 15)
			slots[ns++] = i;
	for (i = 0; i < 256; i++)
		remap[i] = -1;
	remap[0] = 0;
	memset(pal, 0, 768);
	memcpy(pal, am.cmap, 48);
	for (y = 0; y < 184; y++)
		for (x = 0; x < 272; x++) {
			int c = hd[y * 320 + x];
			if (remap[c] < 0) {
				int s;
				if (nrem > ns)
					die("HILL.DAT: too many colours", 0);
				s = slots[nrem - 1];
				remap[c] = s;
				nrem++;
				pal[s * 3] = V8(hd[64000 + c * 3]);
				pal[s * 3 + 1] = V8(hd[64000 + c * 3 + 1]);
				pal[s * 3 + 2] = V8(hd[64000 + c * 3 + 2]);
			}
			idx[(29 + y) * w + 48 + x] = remap[c];
		}
	for (i = 0; i < 3; i++)
		for (y = 0; y < pieces[i][3] - pieces[i][1]; y++)
			for (x = 0; x < pieces[i][2] - pieces[i][0]; x++) {
				u32 k = (u32)(pieces[i][1] + y) * w + pieces[i][0] + x;
				idx[k] = am.px[k] ? idx[(u32)(pieces[i][5] + y) * w + pieces[i][4] + x] : 0;
			}
	write8("hills.agh", idx, 0, am.h, 0x2800, pal);
	printf("hills.agh, PC hill %d colours\n", nrem - 1);
	free(hd);
	free(idx);
	free(am.px);
}

/*------------------------------------------------------- median cut -----*/
/* integer median cut, identical to median_cut() in fodder_pc2aga.py */
#define MAXU 1024
static u8 ur[MAXU], ug[MAXU], ub[MAXU];
static u32 ucnt[MAXU];
static int nu, uord[MAXU], ubox[MAXU], hhead[1024], hnext[MAXU];
static int bs[16], be[16];

static int uindex(int r, int g, int b)
{
	int h = (r * 31 + g * 7 + b) & 1023, i;
	for (i = hhead[h]; i >= 0; i = hnext[i])
		if (ur[i] == r && ug[i] == g && ub[i] == b)
			return i;
	if (nu >= MAXU)
		die("too many colours", 0);
	ur[nu] = r;
	ug[nu] = g;
	ub[nu] = b;
	ucnt[nu] = 0;
	hnext[nu] = hhead[h];
	hhead[h] = nu;
	return nu++;
}

static int ch_of(int i, int ch)
{
	return ch == 0 ? ur[i] : ch == 1 ? ug[i] : ub[i];
}

static u32 ckey(int i, int ch)
{
	return (u32)ch_of(i, ch) << 24 | (u32)ur[i] << 16 | (u32)ug[i] << 8 | ub[i];
}

/* pix[]: unique colour index per pixel; -> pal (n x rgb), returns boxes */
static int mediancut(int n, u8 *pal)
{
	int nb = 1, i, j;
	for (i = 0; i < nu; i++)
		uord[i] = i;
	bs[0] = 0;
	be[0] = nu;
	while (nb < n) {
		int best = 0, bi = -1, bch = 0, ch, k;
		u32 total = 0, acc = 0;
		for (i = 0; i < nb; i++) {
			if (be[i] - bs[i] < 2)
				continue;
			for (ch = 0; ch < 3; ch++) {
				int mn = 255, mx = 0;
				for (j = bs[i]; j < be[i]; j++) {
					int v = ch_of(uord[j], ch);
					if (v < mn) mn = v;
					if (v > mx) mx = v;
				}
				if (mx - mn > best) {
					best = mx - mn;
					bi = i;
					bch = ch;
				}
			}
		}
		if (bi < 0)
			break;
		for (i = bs[bi] + 1; i < be[bi]; i++) {
			int v = uord[i];
			u32 kv = ckey(v, bch);
			for (j = i; j > bs[bi] && ckey(uord[j - 1], bch) > kv; j--)
				uord[j] = uord[j - 1];
			uord[j] = v;
		}
		for (i = bs[bi]; i < be[bi]; i++)
			total += ucnt[uord[i]];
		k = 0;
		while (k < be[bi] - bs[bi] - 1) {
			acc += ucnt[uord[bs[bi] + k]];
			k++;
			if (2 * acc >= total)
				break;
		}
		bs[nb] = bs[bi] + k;
		be[nb] = be[bi];
		be[bi] = bs[bi] + k;
		nb++;
	}
	for (i = 0; i < nb; i++) {
		u32 cnt = 0, sr = 0, sg = 0, sb = 0;
		for (j = bs[i]; j < be[i]; j++) {
			int u = uord[j];
			cnt += ucnt[u];
			sr += ur[u] * ucnt[u];
			sg += ug[u] * ucnt[u];
			sb += ub[u] * ucnt[u];
			ubox[u] = i;
		}
		pal[i * 3] = (sr + cnt / 2) / cnt;
		pal[i * 3 + 1] = (sg + cnt / 2) / cnt;
		pal[i * 3 + 2] = (sb + cnt / 2) / cnt;
	}
	return nb;
}

/*--------------------------------------------------------------- play ---*/
static const char *terrains[5] = { "jun", "des", "ice", "mor", "int" };
#define MID_FILL 40
#define P2_OVERLAP 2
#define FGND_SKIP 2

struct layer { u8 *img; int rows; u8 vga[768]; };

static void loadlayer(const char *ter, int n, struct layer *l)
{
	char nm[16];
	u32 sz;
	u8 *t;
	int i;
	sprintf(nm, "%sP%d.DAT", ter, n);
	for (i = 0; i < 3; i++)
		nm[i] -= 32;
	t = pcread(nm, &sz);
	l->img = modex(t, sz - 768, &l->rows);
	memcpy(l->vga, t + sz - 768, 768);
	free(t);
}

static int sky_keep(int t)
{
	return t == 2 || t == 3;	/* ice, mor */
}

static void do_play(void)
{
	/* bands in processing order: sky, fgnd, mid, fgn2 (sheet rows) */
	static const int band_y0[4] = { 0, 64, 176, 252 }, band_y1[4] = { 64, 176, 251, 300 };
	static const int band_layer[4] = { 4, 5, 3, 1 };
	static const int palorder[4] = { 0, 2, 1, 3 };	/* file: sky mid fgnd fgn2 */
	int t;
	u32 sz;
	u8 *ph = pcread("PARAHELI.DAT", &sz);
	for (t = 0; t < 5; t++) {
		static char nm[32];
		static struct pic am;
		static struct layer L[4], p2;
		static u16 cols[4][16];
		int b, x, y, i, *pix;
		u8 *idx, *comp, *pl[4];
		FILE *f;
		sprintf(nm, "%splay.lbm", terrains[t]);
		if (!ilbm(nm, &am)) {
			printf("%s missing, skipped\n", nm);
			continue;
		}
		idx = am.px;
		for (b = 0; b < 4; b++)
			loadlayer(terrains[t], band_layer[b], &L[b]);
		/* forest band: P5 bottom aligned, P2 crown edge above it */
		loadlayer(terrains[t], 2, &p2);
		{
			int band = 112, top5 = band - L[1].rows, top2 = top5 - p2.rows + P2_OVERLAP;
			comp = xalloc(320 * band);
			for (y = 0; y < p2.rows; y++)
				if (top2 + y >= 0 && top2 + y < band)
					for (x = 0; x < 320; x++)
						if (p2.img[y * 320 + x])
							comp[(top2 + y) * 320 + x] = p2.img[y * 320 + x];
			for (y = 0; y < L[1].rows; y++)
				if (top5 + y >= 0 && top5 + y < band)
					for (x = 0; x < 320; x++)
						if (L[1].img[y * 320 + x])
							comp[(top5 + y) * 320 + x] = L[1].img[y * 320 + x];
			free(L[1].img);
			L[1].img = comp;
			L[1].rows = band;
			free(p2.img);
		}
		for (b = 0; b < 4; b++) {
			int y0 = band_y0[b], band = band_y1[b] - y0, rows = L[b].rows;
			static u8 qpal[48];
			pix = xalloc(sizeof(int) * 320 * band);
			nu = 0;
			for (i = 0; i < 1024; i++)
				hhead[i] = -1;
			for (y = 0; y < band; y++) {
				int sy;
				if (b == 1)
					sy = y - (band - rows);
				else if (b == 0 && sky_keep(t)) {
					sy = y % (2 * rows);
					if (sy >= rows)
						sy = 2 * rows - 1 - sy;
				} else if (b == 2 && rows < band) {
					int k = rows < MID_FILL ? rows : MID_FILL;
					sy = y < k ? y : k + (y - k) * (rows - k) / (band - k);
				} else
					sy = y * rows / band;
				for (x = 0; x < 320; x++) {
					int c = sy >= 0 && sy < rows ? L[b].img[sy * 320 + x] : 0;
					u8 *v = 0;
					if (c)
						v = L[b].vga + c * 3;
					else if (b == 2 && y >= MID_FILL) {
						/* gaps in front of the forest: sky, mirrored upwards */
						int j = 64 - 1 - (y - MID_FILL), srows = L[0].rows, ssy;
						if (j < 0)
							j = 0;
						if (sky_keep(t)) {
							ssy = j % (2 * srows);
							if (ssy >= srows)
								ssy = 2 * srows - 1 - ssy;
						} else
							ssy = j * srows / 64;
						v = L[0].vga + L[0].img[ssy * 320 + x] * 3;
					}
					if (v) {
						int u = uindex(V8(v[0]), V8(v[1]), V8(v[2]));
						ucnt[u]++;
						pix[y * 320 + x] = u;
					} else
						pix[y * 320 + x] = -1;
				}
			}
			if (!nu) {
				uindex(0, 0, 0);
				ucnt[0] = 1;
			}
			memset(qpal, 0, 48);
			mediancut(15, qpal);
			for (i = 0; i < 320 * band; i++)
				idx[y0 * 320 + i] = pix[i] < 0 ? 0 : ubox[pix[i]] + 1;
			if (b == 1)
				for (i = 0; i < FGND_SKIP * 320; i++)
					idx[y0 * 320 + i] = 0;
			cols[b][0] = 0;
			for (i = 0; i < 15; i++)
				cols[b][i + 1] = (qpal[i * 3] + 8) / 17 << 8 | (qpal[i * 3 + 1] + 8) / 17 << 4 | (qpal[i * 3 + 2] + 8) / 17;
			free(pix);
		}
		for (i = 0; i < 4; i++)
			pl[i] = xalloc(40 * am.h);
		toplanes(idx, 320, am.h, 4, pl, 0);
		sprintf(nm, "%splay.agc", terrains[t]);
		f = create(nm);
		for (i = 0; i < 4; i++) {
			put(f, pl[i], 40 * am.h);
			free(pl[i]);
		}
		for (b = 0; b < 4; b++)
			for (i = 0; i < 16; i++)
				putword(f, cols[palorder[b]][i]);
		putword(f, 1);
		for (i = 0; i < 16; i++) {
			u8 *v = ph + 0xf00 + 0x30 * t + 3 * i;
			putword(f, V4(v[0]) << 8 | V4(v[1]) << 4 | V4(v[2]));
		}
		fclose(f);
		printf("%s\n", nm);
		for (b = 0; b < 4; b++)
			free(L[b].img);
		free(am.px);
	}
	free(ph);
}

/*-------------------------------------------------------------- words ---*/
static void do_words(void)
{
	static const int words[6][4] = {	/* x0 x1 (incl.) y0 y1 */
		{ 0, 127, 199, 219 }, { 112, 190, 176, 196 }, { 0, 99, 179, 199 },
		{ 128, 222, 150, 175 }, { 81, 131, 238, 255 }, { 144, 220, 238, 255 } };
	int t;
	for (t = 0; t < 5; t++) {
		static char nm[32];
		static struct pic am;
		u8 *d, *pl[4];
		u32 sz;
		int i, x, y, p;
		FILE *f;
		sprintf(nm, "%scopt.lbm", terrains[t]);
		if (!ilbm(nm, &am)) {
			printf("%s missing, skipped\n", nm);
			continue;
		}
		if (am.w != 320 || am.h != 337)
			die("unexpected size: ", nm);
		sprintf(nm, "%sCOPT.DAT", terrains[t]);
		for (i = 0; i < 3; i++)
			nm[i] -= 32;
		d = pcread(nm, &sz);
		for (i = 0; i < 6; i++)
			for (y = words[i][2]; y < words[i][3]; y++)
				for (x = words[i][0]; x <= words[i][1]; x++) {
					u8 b = d[y * 160 + x / 2];
					am.px[y * 320 + x] = x & 1 ? b & 15 : b >> 4;
				}
		sprintf(nm, "%scopt.agw", terrains[t]);
		f = create(nm);
		for (i = 16; i < 32; i++) {
			u8 *v = d + 160 * 337 + 3 * i;
			putword(f, V4(v[0]) << 8 | V4(v[1]) << 4 | V4(v[2]));
		}
		for (p = 0; p < 4; p++)
			pl[p] = xalloc(40 * 105);
		toplanes(am.px + 150 * 320, 320, 105, 4, pl, 0);
		for (p = 0; p < 4; p++) {
			put(f, pl[p], 40 * 105);
			free(pl[p]);
		}
		fclose(f);
		printf("%s\n", nm);
		free(d);
		free(am.px);
	}
}

/*------------------------------------------------------- version check ---*/
/* like the slave: CRC16 (ARC, as resload_CRC16) over the first $2000 bytes
   of the unpacked data/fodderc. Return code: 0 en1 (supported), 5 another
   known version, 10 unknown or missing */
static int do_check(const char *datadir)
{
	static const struct { u16 crc; const char *name; } ver[] = {
		{ 0xb157, "en1" }, { 0xa1c0, "en2" }, { 0x7b22, "de" },
		{ 0xc3ce, "fr" }, { 0x5723, "it" } };
	static char fn[512];
	u8 *d, *un;
	u32 n, i;
	u16 crc = 0;
	int k;
	path(fn, datadir, "fodderc");
	d = load(fn, &n);
	if (!d) {
		printf("%s not found\n", fn);
		return 10;
	}
	if (!memcmp(d, "RNC", 3)) {
		un = rnc(d, &n);
		free(d);
		d = un;
	}
	for (i = 0; i < 0x2000 && i < n; i++) {
		crc ^= d[i];
		for (k = 0; k < 8; k++)
			crc = crc & 1 ? (crc >> 1) ^ 0xa001 : crc >> 1;
	}
	free(d);
	for (k = 0; k < 5; k++)
		if (crc == ver[k].crc) {
			printf("Cannon Fodder version %s%s\n", ver[k].name, k ? " (not supported, only en1)" : "");
			return k ? 5 : 0;
		}
	printf("unknown version of fodderc (CRC $%04x)\n", crc);
	return 10;
}

/*--------------------------------------------------------------- main ---*/
int main(int argc, char **argv)
{
	static const char *parts[] = { "agb", "title", "photos", "hill", "play", "words" };
	static void (*funcs[])(void) = { do_agb, do_title, do_photos, do_hill, do_play, do_words };
	int i, j, all = argc < 5;
	if (argc == 3 && !stricmp_(argv[1], "CHECK"))
		return do_check(argv[2]);
	if (argc < 4) {
		printf("FodderAGA 1.0 - Cannon Fodder AGA data from the PC version\n"
		       "usage: FodderAGA <CF_ENG.DAT> <amiga data dir> <output dir> [agb title photos hill play words]\n"
		       "       FodderAGA CHECK <amiga data dir>   (rc 0: English version en1)\n");
		return 5;
	}
	amigadir = argv[2];
	outdir = argv[3];
	if (do_check(amigadir))
		die("the Amiga data must be the English version (en1)", 0);
	arc = load(argv[1], &arcsize);
	if (!arc)
		die("cannot open ", argv[1]);
	lz_tables();
	for (i = 0; i < 6; i++) {
		int on = all;
		for (j = 4; j < argc; j++)
			if (!stricmp_(argv[j], parts[i]))
				on = 1;
		if (on)
			funcs[i]();
	}
	free(arc);
	return 0;
}
