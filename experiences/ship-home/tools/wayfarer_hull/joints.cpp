// SPDX-License-Identifier: GPL-3.0-or-later
// Build-time fit check on the plate, housing and trim geometry. A component
// is connected if its triangles share a point, cross or meet within one
// millimetre. That tolerance includes the printed faces of tiny instruments.
// It is not a closed-manifold test. The lift and airlock are apertures.
#include <algorithm>
#include <array>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>
using namespace std;
using Index = unsigned;
namespace {
constexpr double eps = 1.e-13;
constexpr double tolerance = .001;
struct Point {
    double x{}, y{}, z{};
    Point operator+(Point b) const { return {x + b.x, y + b.y, z + b.z}; }
    Point operator-(Point b) const { return {x - b.x, y - b.y, z - b.z}; }
    Point operator*(double d) const { return {x * d, y * d, z * d}; }
    double dot(Point b) const { return x * b.x + y * b.y + z * b.z; }
    Point cross(Point b) const { return {y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x}; }
    double length2() const { return dot(*this); }
    Point low(Point b) const { return {min(x, b.x), min(y, b.y), min(z, b.z)}; }
    Point high(Point b) const { return {max(x, b.x), max(y, b.y), max(z, b.z)}; }
    bool outside(Point b) const { return x > b.x + tolerance || y > b.y + tolerance || z > b.z + tolerance; }
};
ostream& operator<<(ostream& s, Point p) {
    return s << '(' << p.x << ' ' << p.y << ' ' << p.z << ')';
}
struct Triangle {
    Point v[3], lo, hi, delta[3], normal;
    Index mat, id, section;
    Triangle(Point x, Point y, Point z, Index m, Index no, Index i)
        : v{x, y, z}, lo(x.low(y).low(z)), hi(x.high(y).high(z)), delta{y - x, z - y, x - z}, mat(m), id(no),
          section(i) {
        Point n = (y - x).cross(z - x);
        normal = n * (1. / sqrt(max(n.length2(), eps * eps)));
    }
    // Half-space test on the plane of this triangle.
    bool near(Point p) const {
        for (int k = 0; k < 3; k++)
            if ((p - v[k]).dot(normal.cross(delta[k])) < -eps)
                return false;
        return true;
    }
    // Test a projected close vertex and then a true edge-face hit.
    bool crosses(const Triangle& b) const {
        for (int i = 0; i < 3; i++) {
            double d = (v[i] - b.v[0]).dot(b.normal);
            if (abs(d) <= tolerance && b.near(v[i]))
                return true;
            double n = delta[i].dot(b.normal);
            double t = abs(n) > eps ? -d / n : 2.;
            if (t >= 0 && t <= 1 && b.near(v[i] + delta[i] * t))
                return true;
        }
        return false;
    }
    bool touches(const Triangle& b) const {
        if (lo.outside(b.hi) || b.lo.outside(hi))
            return false;
        if (crosses(b) || b.crosses(*this))
            return true;
        // The final case is a close pair of skew edges.
        for (int i = 0; i < 3; i++)
            for (int j = 0; j < 3; j++) {
                Point p = v[i] - b.v[j], a = delta[i], d = b.delta[j];
                double aa = a.length2(), dd = d.length2(), ad = a.dot(d), ap = a.dot(p), dp = d.dot(p);
                if (aa < eps || dd < eps)
                    continue;
                double det = aa * dd - ad * ad;
                double t = det > eps ? clamp((ad * dp - ap * dd) / det, 0., 1.) : 0.;
                double w = (dp + ad * t) / dd;
                if (w < 0 || w > 1) {
                    w = clamp(w, 0., 1.);
                    t = clamp((ad * w - ap) / aa, 0., 1.);
                }
                if ((p + a * t - d * w).length2() <= tolerance * tolerance)
                    return true;
            }
        return false;
    }
};
vector<Index> parents;
Index parent(Index i) {
    return parents[i] == i ? i : parents[i] = parent(parents[i]);
}
void weld(Index x, Index y) {
    x = parent(x);
    y = parent(y);
    parents[max(x, y)] = min(x, y);
}
} // namespace

int main(int argc, char** argv) try {
    if (argc < 3)
        throw runtime_error("expected a count and at least one mesh");
    cout << fixed << setprecision(4);
    auto expected = stoul(argv[1]);
    vector<Triangle> tris;
    vector<string> keys;
    for (int k = 2; k < argc; k++) {
        string base = argv[k];
        auto slash = base.rfind('/');
        keys.push_back(base.substr(slash + 1, base.size() - slash - 5));
        ifstream f(base, ios::binary);
        f.exceptions(ios::badbit | ios::failbit);
        auto read = [&]() {
            Index x;
            f.read((char*)&x, 4);
            return x;
        };
        if (read() != 0x334b4344)
            throw runtime_error("Invalid mesh header");
        for (Index cnt = read(); cnt; --cnt) {
            Index m = read(), n = read(), nidx = read();
            vector<array<float, 3>> raw(n);
            f.read((char*)raw.data(), 12 * n);
            f.seekg(36 * n, ios::cur);
            auto point = [&]() {
                auto a = raw.at(read());
                return Point{a[0], a[1], a[2]};
            };
            for (Index i = 0; i < nidx; i += 3) {
                Point a = point(), b = point(), c = point();
                Index id = tris.size();
                tris.emplace_back(a, b, c, m, id, keys.size() - 1);
                parents.push_back(id);
            }
        }
    }
    // First combine shared vertices from the independent material streams.
    map<array<int, 3>, Index> xyz;
    for (auto& t : tris)
        for (auto p : t.v) {
            array<int, 3> h{(int)round(p.x * 1.e5), (int)round(p.y * 1.e5), (int)round(p.z * 1.e5)};
            auto [it, ok] = xyz.emplace(h, t.id);
            if (!ok)
                weld(it->second, t.id);
        }
    // Sweep along X. Only pairs of overlapping bounds need a proximity test.
    sort(tris.begin(), tris.end(), [](const Triangle& a, const Triangle& b) { return a.lo.x < b.lo.x; });
    for (size_t i = 0; i < tris.size(); i++) {
        auto& a = tris[i];
        for (size_t j = i + 1; j < tris.size() && tris[j].lo.x <= a.hi.x + tolerance; j++) {
            auto& b = tris[j];
            if (a.lo.outside(b.hi) || b.lo.outside(a.hi) || parent(a.id) == parent(b.id))
                continue;
            if (a.touches(b))
                weld(a.id, b.id);
        }
    }
    struct Component {
        Point lo{999, 999, 999}, hi{-999, -999, -999};
        Index count = 0;
        map<string, Index> group;
    };
    map<Index, Component> comps;
    for (auto& t : tris) {
        auto& p = comps[parent(t.id)];
        p.lo = p.lo.low(t.lo);
        p.hi = p.hi.high(t.hi);
        p.count++;
        p.group[keys[t.section] + "." + to_string(t.mat)]++;
    }
    vector<pair<Index, Index>> order;
    for (auto& [i, c] : comps)
        order.emplace_back(c.count, i);
    sort(order.rbegin(), order.rend());
    cout << "Contact check " << keys.front() << "   " << tris.size() << " triangles, " << comps.size() << " of "
         << expected << " expected assemblies\n";
    if (comps.size() == expected)
        return 0;
    for (auto& [n, i] : order) {
        auto& c = comps[i];
        cout << setw(7) << n << " " << (c.lo + c.hi) * .5 << " dim " << c.hi - c.lo << " ";
        for (auto& [k, m] : c.group)
            cout << " " << k << "/" << m;
        cout << "\n";
    }
    return 1;
} catch (const exception& error) {
    cerr << error.what() << "\n";
    return 1;
}
