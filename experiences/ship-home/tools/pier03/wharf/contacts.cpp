// SPDX-License-Identifier: GPL-3.0-or-later
// Bake ambient contact occlusion onto the horizontal timber surfaces only.
// Orthographic height masks at three distances keep the broad penumbra soft.
// Arguments: pier.bin. Appends a zlib compressed 8-bit atlas to this mesh.
#include <cstdint>
#include <cstring>
#include <cmath>
#include <cstdio>
#include <algorithm>
#include <vector>
#include <array>
#include <zlib.h>
using namespace std;

struct P {
    float x, y, z;
};
struct Patch {
    int x, y, w, h; // atlas rect
    float x0, z0, ppu, plane;
    float near, range; // ignore the slab itself and props too high above it
};
static constexpr Patch boards[] = {
    {0, 0, 1280, 2048, -14.f, -21.f, 80.f, .0f, .018f, .52f},
    {1280, 0, 768, 512, -12.62f, -18.19f, 100.f, .863f, .021f, .29f},
    {1280, 512, 768, 512, -10.48f, -12.22f, 190.f, .97f, .013f, .22f},
    {1280, 1024, 768, 512, -10.48f, -12.22f, 190.f, 1.175f, .014f, .21f},
    // The cooperative at ground level reuses the last strip of this map.
    {1280, 1536, 768, 512, -14.3f, -4.f, 42.f, .0f, .018f, .52f}
};
constexpr int S = 2048;
static uint8_t atlas[S * S];

void draw(vector<float>& dist, const Patch& r, P a, P b, P c) {
    float low = min(a.y, min(b.y, c.y)), high = max(a.y, max(b.y, c.y));
    if (high < r.plane + r.near || low > r.plane + r.range)
        return;
    if (max({a.x, b.x, c.x}) < r.x0 || min({a.x, b.x, c.x}) > r.x0 + r.w / r.ppu) return;
    if (max({a.z, b.z, c.z}) < r.z0 || min({a.z, b.z, c.z}) > r.z0 + r.h / r.ppu) return;
    auto project = [&](P p) {
        return P{(p.x - r.x0) * r.ppu - .5f, p.y - r.plane, (p.z - r.z0) * r.ppu - .5f};
    };
    a = project(a);
    b = project(b);
    c = project(c);
    int l = max(0, int(ceil(min({a.x, b.x, c.x})))), t = max(0, int(ceil(min({a.z, b.z, c.z}))));
    int rr = min(r.w - 1, int(floor(max({a.x, b.x, c.x})))), bb = min(r.h - 1, int(floor(max({a.z, b.z, c.z}))));
    float d = (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z);
    if (fabs(d) < 1.e-6)
        return;
    for (int z = t; z <= bb; z++)
        for (int x = l; x <= rr; x++) {
            float u = ((x - a.x) * (c.z - a.z) - (z - a.z) * (c.x - a.x)) / d;
            float v = ((z - a.z) * (b.x - a.x) - (x - a.x) * (b.z - a.z)) / d;
            if (u < -.0001f || v < -.0001f || u + v > 1.0001f)
                continue;
            float y = a.y + (b.y - a.y) * u + (c.y - a.y) * v;
            if (y < r.near || y > r.range)
                continue;
            float& value = dist[z * r.w + x];
            value = min(value, y);
        }
}
// A separable three-pass box approximation to a Gaussian.
void blur(vector<float>& a, vector<float>& b, int w, int h, int rad) {
    for (int y = 0; y < h; y++) {
        auto row = a.data() + y * w;
        float sum = 0;
        for (int x = 0; x <= rad; x++)
            sum += row[x];
        for (int x = 0; x < w; x++) {
            b[x * h + y] = sum / (rad * 2 + 1);
            if (x >= rad)
                sum -= row[x - rad];
            if (x + rad + 1 < w)
                sum += row[x + rad + 1];
        }
    }
}
void resolve(vector<float> const& dist, Patch const& r) {
    vector<float>a(dist.size()), b(dist.size()), occl(dist.size());
    const float power[3] = {.635f, .38f, .19f};
    const float radius[3] = {.062f, .196f, .595f};
    const float penumbra[3] = {.048f, .148f, .386f};
    for (int k = 0; k < 3; k++) {
        int rad = max(1, int(r.ppu * penumbra[k] * r.range + .5));
        for (size_t j = 0; j < dist.size(); j++) {
            float d = max(0.f, dist[j] - r.near);
            a[j] = exp(-d / (r.range * radius[k]));
        }
        for (int n = 0; n < 3; n++) {
            blur(a, b, r.w, r.h, rad);
            blur(b, a, r.h, r.w, rad);
        }
        for (size_t j = 0; j < dist.size(); j++)
            occl[j] += a[j] * power[k];
    }
    for (int z = 0; z < r.h; z++)
        for (int x = 0; x < r.w; x++) {
            float f = max(0.f, min(.89f, occl[z * r.w + x]));
            atlas[(r.y + z) * S + r.x + x] = uint8_t((1. - f) * 255. + .5);
        }
}
int main(int argc, char** argv) {
    if (argc != 2)
        return 1;
    FILE*fp = fopen(argv[1], "rb");
    if (!fp)
        return 2;
    uint32_t head[2] {};
    if (fread(head, sizeof(head), 1, fp) != 1 || head[0] != 0x334B4344u)
        return 3;
    array < vector<float>, sizeof(boards) / sizeof(Patch) > dist;
    memset(atlas, 255, sizeof(atlas));
    for (size_t m = 0; m < dist.size(); m++)
        dist[m].resize(boards[m].w * boards[m].h, 12.f);
    for (unsigned i = 0; i < head[1]; i++) {
        uint32_t block[3];
        if (fread(block, sizeof(block), 1, fp) != 1)
            return 4;
        vector<P>pos(block[1]);
        vector<uint32_t>idx(block[2]);
        if (fread(pos.data(), sizeof(P), pos.size(), fp) != pos.size())
            return 5;
        fseek(fp, pos.size() * 36, SEEK_CUR);
        if (fread(idx.data(), sizeof(uint32_t), idx.size(), fp) != idx.size())
            return 6;
        if (block[0] % 9 == 5)
            continue; // Foliage moves, use live shadows.
        for (size_t j = 0; j < idx.size(); j += 3) {
            auto a = pos.at(idx[j]), b = pos.at(idx[j + 1]), c = pos.at(idx[j + 2]);
            const bool workshop = block[0] >= 5 * 9;
            for (size_t m = 0; m < dist.size(); m++) {
                if ((m == dist.size()-1) == workshop)
                    draw(dist[m], boards[m], a, b, c);
            }
        }
    }
    if (fgetc(fp) != EOF)
        return 7; // a mesh is baked once
    fclose(fp);
    for (size_t m = 0; m < dist.size(); m++)
        resolve(dist[m], boards[m]);
    unsigned long n = compressBound(sizeof(atlas));
    vector<uint8_t>packed(n);
    if (compress2(packed.data(), &n, atlas, sizeof(atlas), 6) != Z_OK)
        return 8;
    fp = fopen(argv[1], "ab");
    if (!fp)
        return 9;
    if (fwrite(packed.data(), n, 1, fp) != 1)
        return 10;
    printf("Contact atlas: %lu bytes\n", n);
    return fclose(fp);
}
