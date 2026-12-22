// SPDX-License-Identifier: GPL-3.0-or-later
// Echo Orchard. Eight wrapped noise octaves, sawn timber and knot generator.
// Build e.g. c++ -O3 -std=c++17 grain.cpp -o grain && ./grain path/to/grain.bin
#include <cmath>
#include <cstdint>
#include <algorithm>
#include <cstdio>
using namespace std;
namespace {
constexpr int S = 1024;
constexpr double tau = 6.283185307179586;
inline double sq(double x) {
    return x * x;
}
inline double interp(double a, double b, double t) {
    return a + t * (b - a);
}
inline double fade(double t) {
    return t * t * (3.0 - 2.0 * t);
}
inline int wrap(int x, int p) {
    return (x % p + p) % p;
}
inline double random2(int x, int y, unsigned seed) {
    unsigned i = unsigned(x) * 345372391u + unsigned(y) * 8573923u + seed * 12133u;
    i = (i ^ (i >> 16)) * 0x7feb352du;
    i = (i ^ (i >> 15)) * 0x846ca68bu;
    i ^= (i >> 16);
    return i * (2.0 / 4294967296.0) - 1.0;
}
double noise(double u, double v, int a, int b, unsigned seed) {
    u *= a;
    v *= b;
    int i = int(floor(u)), j = int(floor(v));
    double tx = fade(u - i), ty = fade(v - j);
    i = wrap(i, a);
    j = wrap(j, b);
    return interp(interp(random2(i, j, seed), random2((i + 1) % a, j, seed), tx),
                  interp(random2(i, (j + 1) % b, seed), random2((i + 1) % a, (j + 1) % b, seed), tx), ty);
}
double field(double u, double v, int x, int y, int n, double fall, unsigned seed) {
    double w = 1., f = 0.;
    for (int i = 0; i < n; i++, x *= 2, y *= 2, w *= fall)
        f += noise(u, v, x, y, seed + i) * w;
    return f;
}
uint8_t pack(double v) {
    return static_cast<uint8_t>(clamp(v, 0., 1.) * 255. + .5);
}
struct Knot {
    double u, v, W, H;
};
const Knot knots[] = {{.113, .157, .036, .030}, {.77, .50, .045, .037},
    {.463, .331, .024, .031}, {.238, .74, .066, .044}, {.844, .939, .037, .04}
};
void surface(double u, double v, uint8_t* texel) {
    const double frost = field(u, v, 8, 8, 7, .64, 510);
    const double rough = field(u, v, 81, 81, 4, .73, 680);
    const double fiber = field(u, v, 163, 421, 2, .84, 113);
    double plankV = v + .015 * noise(u, v, 2, 3, 27) + .006 * field(u, v, 5, 9, 4, .54, 61) + .00066 * frost;
    double knotsInk = 0.;
    for (auto k : knots) {
        double x = (u - k.u) - round(u - k.u), y = (plankV - k.v) - round(plankV - k.v);
        double q = sq(x / k.W) + sq(y / k.H);
        if (q > 13.)
            continue;
        double r = sqrt(q);
        double g = exp(-q * .57);
        plankV += y * g * 1.9;
        knotsInk += .63 * exp(-4.0 * q) + .116 * cos(r * 25. + .7 * frost) * g;
    }
    const double fibers = field(u, plankV, 6, 101, 3, .65, 302);
    const double harsh = field(u, plankV, 16, 256, 2, .69, 324);
    const double broad = field(u, plankV, 3, 33, 3, .69, 341);
    const double phase = tau * (plankV * 36. + .51 * noise(u, plankV, 4, 11,
                                353) + .28 * broad + .24 * sin(tau * plankV * 4.));
    const double ink = pow(.5 + .5 * sin(phase), 6.);
    double scars = max(0., -harsh - .67) * .6;
    double color = .565 + .083 * broad + .068 * fibers + .092 * harsh - .144 * ink - .8 * knotsInk + .037 * rough
                   + .018 * fiber - scars;
    double height = .555 + .069 * broad + .105 * fibers + .063 * harsh - .107 * ink - .34 * knotsInk + .015 *
                    rough + .017 * fiber - scars;
    texel[0] = pack(color);
    texel[1] = pack(height);
    texel[2] = pack(.5 + .257 * frost + .072 * rough + .045 * fiber);
    texel[3] = pack(.5 + .15 * rough + .198 * fiber + .061 * frost);
}
}
int main(int argc, char** argv) {
    if (argc != 2)
        return 1;
    FILE*f = fopen(argv[1], "wb");
    if (!f)
        return 2;
    uint8_t row[S * 4];
    for (int y = 0; y < S; y++) {
        for (int x = 0; x < S; x++)
            surface((x + .5) / S, (y + .5) / S, row + 4 * x);
        if (fwrite(row, sizeof(row), 1, f) != 1)
            return 3;
    }
    return fclose(f);
}
