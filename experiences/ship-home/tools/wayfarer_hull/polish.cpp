// SPDX-License-Identifier: GPL-3.0-or-later
// Contact and penumbra map of the two curved hull skins. The smaller lights
// are too narrow for per-vertex sampling. Store separate warm and mint spill
// so that the game doesn't need local lights at each passing strip.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <embree4/rtcore.h>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>

using namespace std;
namespace {
constexpr int side = 1024;
constexpr int half = side * side;
constexpr float extent = 13.5f;
constexpr float ppm = side / extent;
constexpr float pi = 3.14159265358979f;
constexpr uint32_t dorsal = 6, ventral = 7;

struct Vec {
    float x, y, z;
    Vec operator-(Vec b) const { return {x - b.x, y - b.y, z - b.z}; }
    Vec operator+(Vec b) const { return {x + b.x, y + b.y, z + b.z}; }
    Vec operator*(float k) const { return {x * k, y * k, z * k}; }
};
float dot(Vec a, Vec b) {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}
Vec cross(Vec a, Vec b) {
    return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x};
}
Vec unit(Vec p) {
    return p * (1.f / sqrtf(max(.00000001f, dot(p, p))));
}
struct Sample {
    Vec p{}, normal{};
};
struct Lamp {
    Vec p;
    float size, tint;
};
struct Film {
    float sky = 1.f, key = 1.f, amber = 0.f, mint = 0.f;
};
static_assert(sizeof(Vec) == 12 && sizeof(Lamp) == 20);

Vec project(Vec p) {
    return {p.x * ppm + .5f * side - .5f, p.y, (p.z - .26f) * ppm + .5f * side - .5f};
}

void map_skin(Sample* output, Vec a, Vec b, Vec c, bool top) {
    Vec n = unit(cross(c - a, b - a));
    if (abs(n.y) < .04f)
        return;
    if ((n.y > 0.f) != top)
        n = n * (-1.f);
    Vec p = project(a), q = project(b), r = project(c);
    int x0 = max(0, (int)ceilf(min({p.x, q.x, r.x})));
    int x1 = min(side - 1, (int)floorf(max({p.x, q.x, r.x})));
    int y0 = max(0, (int)ceilf(min({p.z, q.z, r.z})));
    int y1 = min(side - 1, (int)floorf(max({p.z, q.z, r.z})));
    float d = (q.x - p.x) * (r.z - p.z) - (r.x - p.x) * (q.z - p.z);
    if (abs(d) < .00001f)
        return;
    for (int y = y0; y <= y1; ++y)
        for (int x = x0; x <= x1; ++x) {
            float u = ((x - p.x) * (r.z - p.z) - (r.x - p.x) * (y - p.z)) / d;
            float v = ((q.x - p.x) * (y - p.z) - (x - p.x) * (q.z - p.z)) / d;
            if (u < -.0001f || v < -.0001f || u + v > 1.0001f)
                continue;
            auto& target = output[y * side + x];
            Vec pt = a + (b - a) * u + (c - a) * v;
            if (!target.normal.y || (top ? target.p.y < pt.y : target.p.y > pt.y))
                target = {pt, n};
        }
}

float contact(RTCScene scene, Vec p, Vec d, float limit) {
    RTCRayHit ray{};
    ray.ray = {p.x, p.y, p.z, .0012f, d.x, d.y, d.z, 0.f, limit, ~0u, 0, 0};
    ray.hit.geomID = RTC_INVALID_GEOMETRY_ID;
    rtcIntersect1(scene, &ray);
    return ray.ray.tfar;
}

void trace(RTCScene scene, const vector<Sample>& samples, vector<Film>& map, int rays) {
    vector<Vec> hemisphere, disc;
    Vec key = unit({-.51f, .76f, -.43f});
    Vec tangent = unit(cross(key, {0, 1, 0})), bitangent = cross(key, tangent);
    for (int i = 0; i < rays; ++i) {
        float a = 2.39996323f * i, w = (i + .5f) / rays;
        hemisphere.push_back({cosf(a) * sqrtf(w), sqrtf(1.f - w), sinf(a) * sqrtf(w)});
    }
    for (int i = 0; i < max(5, rays / 2); ++i) {
        float a = 2.39996323f * i, w = (i + .5f) / max(5, rays / 2);
        disc.push_back(unit(key + (tangent * cosf(a) + bitangent * sinf(a)) * (.154f * sqrtf(w))));
    }
#pragma omp parallel for schedule(dynamic, 512)
    for (int i = 0; i < (int)samples.size(); ++i) {
        Vec n = samples[i].normal;
        if (!n.y)
            continue;
        Vec p = samples[i].p + n * .0027f;
        Vec u = unit(cross(n, {0, 0, 1})), v = cross(n, u);
        float bulk = 0, dark = 0;
        for (Vec d : hemisphere) {
            float hit = contact(scene, p, u * d.x + n * d.y + v * d.z, 1.76f);
            bulk += (1.f - hit / 1.76f) / (1.f + 3.8f * hit);
        }
        if (i < half) {
            for (Vec d : disc)
                if (contact(scene, p, d, 5.f) < 5.f)
                    dark += 1.f;
        }
        map[i].sky = 1.f - bulk / rays;
        map[i].key = 1.f - dark / disc.size();
    }
}

// A short separable blur removes the discrete samples across broad shadows.
// Preserve the fine contact around bolt heads and raised enamel lettering.
void filter_field(vector<Film>& pixels) {
    vector<Film> scratch(pixels.size());
    for (int pass = 0; pass < 2; ++pass) {
        int stride = pass ? side : 1;
#pragma omp parallel for
        for (int i = 0; i < int(pixels.size()); ++i) {
            Film v = pixels[i];
            if (i > 3 * side && i + 3 * side < int(pixels.size())) {
                v.key = (6.f * v.key + 4.f * (pixels[i - stride].key + pixels[i + stride].key) +
                         pixels[i - stride * 2].key + pixels[i + stride * 2].key) /
                        16.f;
                v.sky = .70f * v.sky + .15f * (pixels[i - stride].sky + pixels[i + stride].sky);
            }
            scratch[i] = v;
        }
        pixels.swap(scratch);
    }
}

void spill(const Lamp& lamp, const vector<Sample>& positions, vector<Film>& film) {
    Vec uv = project(lamp.p);
    float reach = 1.49f * lamp.size;
    int radius = 2 + int(ceilf(reach * ppm));
    for (int j = 0; j < 2; j++)
        for (int y = max(0, int(uv.z) - radius); y <= min(side - 1, int(uv.z) + radius); ++y)
            for (int x = max(0, int(uv.x) - radius); x <= min(side - 1, int(uv.x) + radius); ++x) {
                int i = j * half + y * side + x;
                const auto& target = positions[i];
                if (!target.normal.y)
                    continue;
                Vec delta = lamp.p - target.p;
                float q = dot(delta, delta) / (reach * reach);
                if (q >= 1.f || dot(delta, target.normal) < -.125f)
                    continue;
                float amount = (1.f - q) * (1.f - q) / (1. + 12.f * q);
                if (lamp.tint > 0)
                    film[i].amber += amount;
                else
                    film[i].mint += amount;
            }
}

uint8_t pack(float value) {
    return uint8_t(roundf(clamp(value, 0.f, 1.f) * 255.f));
}

void bake(RTCDevice device, RTCScene scene, ifstream& in, ofstream& out, int rays) {
    vector<Sample> positions(half * 2);
    vector<Film> film(half * 2);
    vector<Lamp> lamps;
    while (true) {
        array<uint32_t, 3> header;
        in.read(reinterpret_cast<char*>(header.data()), 12);
        auto [slot, vertices, indices] = header;
        if (!indices) {
            lamps.resize(vertices);
            in.read(reinterpret_cast<char*>(lamps.data()), vertices * sizeof(Lamp));
            break;
        }
        auto part = rtcNewGeometry(device, RTC_GEOMETRY_TYPE_TRIANGLE);
        auto points = static_cast<Vec*>(
            rtcSetNewGeometryBuffer(part, RTC_BUFFER_TYPE_VERTEX, 0, RTC_FORMAT_FLOAT3, sizeof(Vec), vertices));
        auto faces = static_cast<uint32_t*>(
            rtcSetNewGeometryBuffer(part, RTC_BUFFER_TYPE_INDEX, 0, RTC_FORMAT_UINT3, 12, indices / 3));
        in.read(reinterpret_cast<char*>(points), vertices * sizeof(Vec));
        in.read(reinterpret_cast<char*>(faces), indices * 4);
        if (slot == dorsal || slot == ventral) {
            auto surface = positions.data() + (slot == ventral ? half : 0);
            for (size_t i = 0; i < indices; i += 3) {
                map_skin(surface, points[faces[i]], points[faces[i + 1]], points[faces[i + 2]], slot == dorsal);
            }
        }
        rtcCommitGeometry(part);
        rtcAttachGeometry(scene, part);
        rtcReleaseGeometry(part);
    }
    rtcCommitScene(scene);
    trace(scene, positions, film, rays);
    filter_field(film);
    for (const auto& lens : lamps)
        spill(lens, positions, film);
    vector<uint8_t> bytes;
    bytes.reserve(film.size() * 4);
    for (auto v : film) {
        bytes.insert(bytes.end(), {pack(v.sky), pack(v.key), pack(v.amber), pack(v.mint)});
    }
    out.write(reinterpret_cast<const char*>(bytes.data()), bytes.size());
}
} // namespace

int main(int argc, char** argv) {
    if (argc != 4) {
        cerr << "usage: polish optics.mesh enamel.raw samples\n";
        return 2;
    }
    ifstream source(argv[1], ios::binary);
    ofstream result(argv[2], ios::binary);
    source.exceptions(ios::failbit | ios::badbit);
    result.exceptions(ios::failbit | ios::badbit);
    auto device = rtcNewDevice("threads=4");
    if (!device)
        throw runtime_error("Embree unavailable");
    auto scene = rtcNewScene(device);
    bake(device, scene, source, result, clamp(stoi(argv[3]), 4, 96));
    rtcReleaseScene(scene);
    bool ok = rtcGetDeviceError(device) == RTC_ERROR_NONE;
    rtcReleaseDevice(device);
    return ok ? 0 : 1;
}
