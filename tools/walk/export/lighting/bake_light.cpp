// Offline diffuse transport for the Godot walk. Input is the opaque triangle
// stream from bake_light.py. Coordinates are Godot metres with +Y up.
#include <embree4/rtcore.h>

#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <thread>
#include <vector>

using byte = uint8_t;
struct Vec {
    float x, y, z;
    Vec operator+(Vec v) const { return {x+v.x, y+v.y, z+v.z}; }
    Vec operator-(Vec v) const { return {x-v.x, y-v.y, z-v.z}; }
    Vec operator*(float a) const { return {x*a, y*a, z*a}; }
    float dot(Vec v) const { return x*v.x + y*v.y + z*v.z; }
    Vec unit() const { return *this * (1.f / std::sqrt(std::max(1e-16f, dot(*this)))); }
};
struct Placement {
    Vec x, y, z, origin;
    Vec transform(Vec v) const { return x*v.x + y*v.y + z*v.z; }
};
struct Lamp { Vec position, direction, rgb; float power, size; };
struct Face { uint32_t a, b, c; };
struct Sample { byte red, green, blue, alpha; };
struct Instance { Placement placement; int mesh; };
struct Bounds { Vec lo, hi; };
struct Surface { uint16_t material; int16_t millimetres; };

static RTCScene world;
static RTCDevice device;
static Vec sun;
static std::vector<Lamp> lamps;
static std::vector<Instance> instances;
static std::vector<std::vector<uint16_t>> rows;
static std::vector<Vec> colour;
static std::vector<byte> ground_type;
static std::vector<Bounds> props;
static float saturate(float x) { return std::clamp(x, 0.f, 1.f); }
static byte pack(float x) { return byte(255.f * saturate(x) + .5f); }

template <typename T> static std::vector<T> read_array() {
    uint32_t count;
    if (fread(&count, 4, 1, stdin) != 1) std::abort();
    std::vector<T> v(count);
    if (count && fread(v.data(), sizeof(T), count, stdin) != count) std::abort();
    return v;
}

static RTCScene mesh_scene(const std::vector<Vec>& vertices, const std::vector<Face>& faces) {
    auto model = rtcNewScene(device);
    auto geometry = rtcNewGeometry(device, RTC_GEOMETRY_TYPE_TRIANGLE);
    auto xyz = static_cast<Vec*>(rtcSetNewGeometryBuffer(geometry, RTC_BUFFER_TYPE_VERTEX, 0,
                                                       RTC_FORMAT_FLOAT3, sizeof(Vec), vertices.size()));
    auto tri = static_cast<Face*>(rtcSetNewGeometryBuffer(geometry, RTC_BUFFER_TYPE_INDEX, 0,
                                                         RTC_FORMAT_UINT3, sizeof(Face), faces.size()));
    std::copy(vertices.begin(), vertices.end(), xyz);
    std::copy(faces.begin(), faces.end(), tri);
    rtcCommitGeometry(geometry);
    rtcAttachGeometry(model, geometry);
    rtcReleaseGeometry(geometry);
    rtcCommitScene(model);
    return model;
}

static void load() {
    world = rtcNewScene(device);
    sun = read_array<Vec>().at(0);
    lamps = read_array<Lamp>();
    colour = read_array<Vec>();
    ground_type = read_array<byte>();
    while (true) {
        auto poses = read_array<Placement>();
        if (poses.empty()) break;
        auto vertices = read_array<Vec>();
        auto faces = read_array<Face>();
        int mesh = int(rows.size());
        rows.push_back(read_array<uint16_t>());
        if (rows.back().size() != faces.size()) std::abort();
        auto model = mesh_scene(vertices, faces);
        for (auto &pose : poses) {
            auto instance = rtcNewGeometry(device, RTC_GEOMETRY_TYPE_INSTANCE);
            rtcSetGeometryInstancedScene(instance, model);
            rtcSetGeometryTransform(instance, 0, RTC_FORMAT_FLOAT3X4_COLUMN_MAJOR, &pose);
            rtcCommitGeometry(instance);
            rtcAttachGeometryByID(world, instance, unsigned(instances.size()));
            instances.push_back({pose, mesh});
            rtcReleaseGeometry(instance);
        }
        rtcReleaseScene(model);
    }
    props = read_array<Bounds>();
    rtcCommitScene(world);
    fprintf(stderr, "Lighting: %zu opaque placements, %zu local lights\n", instances.size(), lamps.size());
}

static RTCRay ray(Vec p, Vec d, float range) {
    return {p.x, p.y, p.z, .006f, d.x, d.y, d.z, 0.f, range, 0xffffffff, 0, 0};
}
static bool visible(Vec p, Vec d, float range) {
    auto r = ray(p, d, range);
    rtcOccluded1(world, &r);
    return r.tfar > 0;
}
static RTCRayHit hit(Vec p, Vec d, float range) {
    RTCRayHit r{};
    r.ray = ray(p,d,range);
    r.hit.geomID = RTC_INVALID_GEOMETRY_ID;
    rtcIntersect1(world, &r);
    return r;
}
static int material(const RTCHit &h) {
    return rows[instances[h.instID[0]].mesh][h.primID];
}
static Vec world_normal(const RTCHit &h) {
    auto &t = instances[h.instID[0]].placement;
    return t.transform({h.Ng_x/t.x.dot(t.x), h.Ng_y/t.y.dot(t.y), h.Ng_z/t.z.dot(t.z)}).unit();
}

// Stratified directions, with a reproducible rotation per texel.
static float rotation(unsigned k) {
    k = (k ^ (k >> 16)) * 0x7feb352d;
    k = (k ^ (k >> 15)) * 0x846ca68b;
    return (k & 65535) * (6.2831853f / 65536.f);
}
static Vec direction(float y, float a) {
    float r = std::sqrt(1.f-y*y);
    return {r*std::cos(a), y, r*std::sin(a)};
}

static Sample probe(Vec p, float phase, int rays, const std::vector<const Lamp*> &nearby) {
    Vec bounce{};
    float sky = 0;
    for (int k=0; k<rays; ++k) {
        Vec d = direction((k+.5f) * (2.f/rays) - 1.f, phase + k*2.3999632f);
        auto r = hit(p, d, 60.f);
        if (r.hit.geomID == RTC_INVALID_GEOMETRY_ID) {
            sky += std::max(0.f,d.y);
            continue;
        }
        Vec n = world_normal(r.hit);
        if (n.dot(d)>0) n = n*-1;
        Vec at = p + d*r.ray.tfar + n*.014f;
        float light = .04f + .12f * std::max(n.y, 0.f);
        if (n.dot(sun) > 0 && visible(at, sun, 85.f))
            light += 1.1f * n.dot(sun);
        bounce = bounce + colour[material(r.hit)] * light;
    }
    bounce = bounce * (1.f / rays);
    // Integrate the nearby area and point emitters into the low-frequency
    // field. Ray tests stop spill through closed floors and room dividers.
    for (auto lamp : nearby) {
        Vec diff = lamp->position-p;
        float r2 = diff.dot(diff);
        if (r2>100.f || r2<.001f) continue;
        Vec dir = diff.unit();
        float cosine = lamp->size < 0 ? 1.f : std::max(0.f, -dir.dot(lamp->direction));
        if (cosine < .01f) continue;
        float intensity = lamp->power*cosine*(1.f-r2*.01f) / (r2+1.3f+lamp->size*lamp->size*.35f);
        if (intensity > .03f && visible(p,dir,std::max(.05f,std::sqrt(r2)-.22f))) {
            // Low-frequency fill from pendants and the wide window lights.
            // Large softboxes light a larger area than the pendant shades.
            float efficacy = lamp->size > 1.45f ? .012f : .008f;
            bounce = bounce + lamp->rgb * (efficacy*intensity);
        }
    }
    return {pack(bounce.x*2), pack(bounce.y*2), pack(bounce.z*2), pack(sky*4/rays)};
}

template<class Work> static void parallel(int count, Work work) {
    std::atomic<int> next(0);
    std::vector<std::thread> workers;
    for (unsigned i=0; i<std::min(10u, std::max(1u,std::thread::hardware_concurrency())); ++i)
        workers.emplace_back([&] {
            for (int id=next++; id<count; id=next++) work(id);
        });
    for (auto &t : workers) t.join();
}

static void field(int rays) {
    constexpr int side=512, layers=32;
    std::vector<Sample> out(side*side*layers);
    parallel(side*layers, [&](int line) {
        float y = (line / side + .5f)*.75f;
        float z = (line % side + .5f)*.75f - 272.f;
        std::vector<const Lamp*> nearby;
        for (auto &l : lamps)
            if (std::abs(l.position.y-y)<10 && std::abs(l.position.z-z)<10)
                nearby.push_back(&l);
        for (int i=0; i<side; ++i) {
            Vec p{(i+.5f)*.75f - 192.f, y, z};
            int k = line*side+i;
            out[k] = probe(p, rotation(k), rays, nearby);
        }
        if ((line+1)%2048==0) fprintf(stderr, "Indirect light %d/%d layers\n", (line+1)/side, layers);
    });
    if (fwrite(out.data(),sizeof(Sample),out.size(),stdout) != out.size()) std::abort();
}

// A finer cosine-weighted contact field over paths, lawns, tree wells and
// thresholds. Record the surface class for off-line distance transforms.
static void grounds(int rays, int side, float pitch, float center_z) {
    std::vector<Sample> out(side*side);
    std::vector<Surface> surfaces(side*side);
    parallel(side, [&](int j) {
        for (int i=0; i<side; ++i) {
            int k = j*side+i;
            Vec p{(i+.5f-side*.5f)*pitch, .265f, (j+.5f-side*.5f)*pitch+center_z};
            auto floor = hit(p, {0,-1,0}, .65f);
            if (floor.hit.geomID == RTC_INVALID_GEOMETRY_ID) {
                out[k]={255,255,0,0};
                surfaces[k]={65535,0};
                continue;
            }
            surfaces[k] = {uint16_t(material(floor.hit)), int16_t(std::round((p.y-floor.ray.tfar)*1000))};
            p.y += .02f-floor.ray.tfar;
            float a = rotation(k);
            float local = 0, sky = 0;
            for (int n=0; n<rays; ++n) {
                Vec d = direction(std::sqrt((n+.5f)/rays), a+n*2.3999632f);
                auto r = hit(p, d, 22);
                local += saturate(r.ray.tfar / 1.7f);
                sky += saturate(r.ray.tfar / 14.f);
            }
            out[k] = {pack(local/rays), pack(sky/rays), ground_type[material(floor.hit)], 255};
        }
        if ((j+1)%1024==0) fprintf(stderr, "Contact %d/%d rows\n", j+1,side);
    });
    if (fwrite(out.data(),sizeof(Sample),out.size(),stdout) != out.size()) std::abort();
    if (fwrite(surfaces.data(),sizeof(Surface),surfaces.size(),stdout) != surfaces.size()) std::abort();
}

// Test the three sunward faces of expanded world bounds. If even one ray
// reaches the sun, keep drawing the live shadow. Never cull the prop itself.
static void sheltered() {
    std::vector<byte> inside(props.size());
    parallel(int(props.size()), [&](int k) {
        auto bounds = props[k];
        Vec size = bounds.hi-bounds.lo;
        int nx = int(std::ceil(size.x/.21f)), ny = int(std::ceil(size.y/.21f)), nz = int(std::ceil(size.z/.21f));
        for (int j=0;j<=ny;++j) for (int i=0;i<=nx;++i) for (int l=0;l<=nz;++l) {
            if (j!=ny && i!=(sun.x>0 ? nx : 0) && l!=(sun.z>0 ? nz : 0)) continue;
            Vec p = bounds.lo + Vec{size.x*i/nx, size.y*j/ny, size.z*l/nz};
            if (visible(p,sun,55.f)) return;
        }
        inside[k]=1;
    });
    if (fwrite(inside.data(),1,inside.size(),stdout) != inside.size()) std::abort();
}

// A local cosine integral for furniture with feet much smaller than one
// ground texel. Trace against the actual model and move its projection with
// it. No chair or desk position is imprinted in this texture.
static void contacts() {
    constexpr int side = 192, rays = 192;
    std::vector<byte> image(side * side);
    while (true) {
        auto box = read_array<Bounds>();
        if (box.empty()) break;
        auto vertices = read_array<Vec>();
        auto faces = read_array<Face>();
        world = mesh_scene(vertices, faces);
        Vec size = box[0].hi - box[0].lo;
        parallel(side, [&](int j) {
            for (int i=0; i<side; ++i) {
                int k = j*side+i;
                float x = (i+.5f)/side, z = (j+.5f)/side;
                Vec p = box[0].lo + Vec{size.x*x, 0, size.z*z};
                float weight = 0.f, phase = rotation(k);
                for (int n=0; n<rays; ++n) {
                    Vec d = direction(std::sqrt((n+.5f)/rays), phase+n*2.3999632f);
                    float r = hit(p, d, 1.8f).ray.tfar;
                    weight += saturate(1.f-r*r/(1.8f*1.8f));
                }
                float edge = std::min(size.x*std::min(x,1.f-x), size.z*std::min(z,1.f-z));
                float fade = saturate(edge/.37f);
                image[k] = pack((weight / rays) * fade*fade*(3.f-2.f*fade));
            }
        });
        if (fwrite(image.data(),1,image.size(),stdout) != image.size()) std::abort();
        rtcReleaseScene(world);
    }
}

int main(int argc, char** argv) {
    device = rtcNewDevice("threads=8");
    if (!device) std::abort();
    rtcSetDeviceErrorFunction(device, [](void*, RTCError, const char* msg){
        fprintf(stderr, "Embree: %s\n", msg);
        std::abort();
    }, nullptr);
    if (argc == 2 && !std::strcmp(argv[1], "--contacts")) {
        contacts();
    } else {
        load();
        int rays = argc>1 ? std::max(4,atoi(argv[1])) : 128;
        field(rays);
        grounds(std::max(8,rays/3),4096,.09375f,-80.f);
        // The outer grounds share the 768 m sun map's centre. A coarser
        // survey reaches the back of the track and all four perimeter roads.
        grounds(std::max(8,rays/4),3072,.25f,-110.f);
        sheltered();
        rtcReleaseScene(world);
    }
    rtcReleaseDevice(device);
}
