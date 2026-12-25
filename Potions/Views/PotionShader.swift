/// The Metal code that draws one popover Potion: a glass bottle, ray-marched as a solid,
/// with light moving inside the liquid.
///
/// Each `PotionStyle` is compiled as its own shader. They share the camera, the lights,
/// the shadow and the way a ray passes through the glass; `lowPoly` and `smooth` add
/// their shapes and colours. Both are compiled when the app runs rather than by Xcode, so
/// building the app and its scripts doesn't need Xcode's separate Metal toolchain download.
enum PotionShader {
    /// One style's whole source, ready to compile.
    static func source(for style: PotionStyle) -> String {
        """
        #include <metal_stdlib>
        using namespace metal;

        // One frame's inputs, in the order PotionFrame.values lays them out.
        struct Potion {
            float4 stopper;    // offset from the neck (x, y), tilt, offset toward the viewer
            float4 palette[8]; // PotionPalette's colours, in order
            float2 slosh;      // the liquid surface's slope
            float2 size;       // in pixels
            float time;
            float surface;     // the liquid's height, in the bottle's own units
            float isDark;
            float isStale;
            float hasLiquid;
            float lean;
            float low;
            float ripple;
            float effect;      // PotionEffect.shaderIndex
            float turn;
            float isTall;      // the 7d Potion's taller, narrower bottle
            float unused;
        \(shared)
        \(style == .lowPoly ? lowPoly : smooth)
        \(drawing)
        };

        struct Corner { float4 position [[position]]; };

        vertex Corner potionVertex(uint id [[vertex_id]]) {
            return { float4(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0, 0.0, 1.0) };
        }

        fragment float4 potionFragment(Corner in [[stage_in]], constant Potion &frame [[buffer(0)]]) {
            Potion potion = frame;
            float4 color = potion.draw(float2(in.position.x, potion.size.y - in.position.y));
            return float4(min(color.rgb, color.a), color.a);
        }
        """
    }

    /// What both styles build on. A bottle is up to 2 units wide, its belly centred on the
    /// origin, with y up.
    private static let shared = """
    #define SUN float3(-0.50, 0.68, 0.54)
    #define WHITE float3(1.0, 1.0, 1.0)
    #define PITCH 0.235
    #define NORMAL(shape, p) normalize(float3( \\
        shape(p + float3(0.002, 0.0, 0.0)) - shape(p - float3(0.002, 0.0, 0.0)), \\
        shape(p + float3(0.0, 0.002, 0.0)) - shape(p - float3(0.0, 0.002, 0.0)), \\
        shape(p + float3(0.0, 0.0, 0.002)) - shape(p - float3(0.0, 0.0, 0.002))))

    float unit(float x) { return clamp(x, 0.0, 1.0); }

    // Like smoothstep, but the edges may run either way.
    float ramp(float from, float to, float x) {
        float t = unit((x - from) / (to - from));
        return t * t * (3.0 - 2.0 * t);
    }

    float2 turned(float2 p, float angle) {
        float c = cos(angle), s = sin(angle);
        return float2(p.x * c - p.y * s, p.x * s + p.y * c);
    }

    // A repeatable "random" number from 0 to 1.
    float random(float seed) { return fract(sin(seed * 127.1) * 43758.5453); }

    float grey(float3 c) { return dot(c, float3(0.3, 0.59, 0.11)); }

    // Premultiplied "a over b".
    float4 over(float4 a, float4 b) { return a + b * (1.0 - a.a); }

    // MARK: The neck and stopper, smaller on the tall bottle

    float neckScale() { return isTall < 0.5 ? 1.0 : 0.70; }
    float neckHeight() { return isTall < 0.5 ? 0.59 : 0.62; }

    // From the bottle's units to the neck's, which are the 5h bottle's.
    float3 onNeck(float3 p) {
        return float3(p.x / neckScale(), (p.y - neckHeight()) / neckScale() + 0.59, p.z / neckScale());
    }

    // From the bottle's units to the stopper's own, wherever it is.
    float3 inStopper(float3 p) {
        p -= float3(stopper.x, neckHeight() + 0.83 * neckScale() + stopper.y, stopper.w);
        return float3(turned(p.xy, stopper.z), p.z) / neckScale();
    }

    // MARK: Studio light

    // One big window, up and to the left.
    float window(float3 r) {
        float3 across = normalize(cross(float3(0.0, 1.0, 0.0), SUN)), up = cross(SUN, across);
        float z = dot(r, SUN);
        if (z < 0.0) return 0.0;
        float2 q = abs(float2(dot(r, across), dot(r, up)) / z - float2(0.0, 0.02)) - float2(0.14, 0.24);
        float d = length(max(q, float2(0.0, 0.0))) + min(max(q.x, q.y), 0.0) - 0.2;
        return 1.0 - ramp(-0.03, 0.05, d);
    }

    // A tall soft strip on the right.
    float strip(float3 r) {
        return ramp(0.10, 0.0, abs(r.x - 0.86)) * ramp(-0.55, -0.1, r.y) * ramp(0.62, 0.2, r.y);
    }
    """

    /// Follows a ray through a bottle whose shapes and colours come from the style.
    private static let drawing = """
    // The soft shadow, and the light the liquid throws beside it.
    float4 floorColor(float3 eye, float3 ray, float2 uv) {
        float2 ground = (eye + ray * ((-0.88 - eye.y) / ray.y)).xz;
        float2 g = ground / (isTall < 0.5 ? 1.0 : TALL_FOOT);
        float2 q = g - float2(0.07, -0.02);
        float edge = ramp(0.5, 0.43, abs(uv.x)) * ramp(0.5, 0.43, abs(uv.y));
        float shade = 0.40 * exp(-dot(q, q) * 1.75) * ramp(0.5, 0.36, abs(uv.x)) * ramp(0.5, 0.44, abs(uv.y));
        shade = (shade + 0.36 * ramp(0.95, 0.25, length(g))) * mix(0.62, 1.25, isDark);
        float4 c = float4(mix(float3(0.20, 0.12, 0.10), WHITE * 0.0, isDark) * shade, shade);

        float2 k = turned(g - float2(0.62, -0.30), 0.35) * float2(1.25, 2.0);
        float light = exp(-dot(k, k) * 2.6) * ramp(0.5, 0.40, uv.x) * hasLiquid * (1.0 - isStale * 0.8);
        c = over(float4(thrownLight(g) * light * 0.62, light * mix(0.5, 0.42, isDark)), c);

        float2 fallen = ground - stopper.xw;
        float small = 0.35 * exp(-dot(fallen, fallen) * 9.0) * ramp(-1.2, -1.8, stopper.y) * edge;
        return over(float4(float3(0.1, 0.05, 0.03) * small, small), c);
    }

    // What's seen through the front glass at `p`.
    float4 contents(float3 p, float3 n, float3 ray, float facing) {
        float3 glass = mix(float3(0.80, 0.86, 0.93), float3(0.62, 0.70, 0.86), isDark);
        float3 bent = refract(ray, n, 1.0 / 1.05);
        float s = 0.02, near = 1.0;
        bool isHollow = false;
        for (int i = 0; i < 40; i++) {
            float d = inside(p + bent * s);
            near = min(near, d);
            if (d < 0.0015) { isHollow = true; break; }
            s += max(d * 0.9, 0.004);
            if (s > 1.6 || outside(p + bent * s) > 0.01) break;
        }

        if (!isHollow) { // Only glass: the bright, thick rim, picking up some liquid.
            float lit = hasLiquid * ramp(surface + 0.45, surface - 0.35, p.y);
            float3 c = mix(thickGlass(glass, n, lit), WHITE, ramp(0.2, 0.9, dot(n, SUN)) * 0.35);
            float alpha = mix(0.42, mix(0.80, 0.66, isDark), ramp(0.55, 0.0, facing));
            float line = ramp(0.022, 0.0, near) * 0.55;
            return over(float4(line, line, line, line), float4(c, 1.0) * alpha);
        }

        float3 up = normalize(float3(slosh.x, 1.0, slosh.y));
        float3 q = p + bent * s;
        bool isWet = hasLiquid > 0.5 && dot(q, up) < surface;
        float3 d = isWet ? normalize(mix(ray, bent, 0.8)) : ray;
        float far = 0.03;
        for (int i = 0; i < 44; i++) {
            float room = -inside(q + d * far);
            if (room < 0.0015) break;
            far += max(room * 0.92, 0.004);
        }
        float3 end = q + d * far;
        float toTop = (surface - dot(q, up)) / dot(d, up);
        if (isWet) return float4(liquid(q, toTop > 0.0 ? min(toTop, far) : far, end, n, d, up), 1.0);

        float stopAt = 0.0, stopNear = 1000.0;
        for (int i = 0; i < 24; i++) {
            stopNear = plug(q + d * stopAt);
            if (stopNear < 0.003 || stopAt > far) break;
            stopAt += stopNear;
        }
        if (stopNear < 0.003 && stopAt < far) {
            float3 g = q + d * stopAt;
            return float4(plugColor(g, NORMAL(plug, g), d) * 0.92, 1.0);
        }
        if (hasLiquid > 0.5 && toTop > -0.02 && toTop < far + 0.06) {
            return over(float4(glass, 1.0) * 0.04, float4(liquidTop(q + d * toTop, d, up), 1.0));
        }

        // Air, then the far glass.
        float3 back = NORMAL(inside, end);
        float rim = pow(1.0 - unit(abs(dot(back, d))), 2.4);
        float glow = hasLiquid * ramp(0.75, 0.0, end.y - surface) * 0.30;
        float alpha = 0.10 + 0.30 * rim + glow * 0.45 + window(reflect(d, -back)) * 0.16;
        return float4(farGlass(mix(glass, WHITE, 0.35), end, glow, rim), 1.0) * unit(alpha);
    }

    // The colour at a pixel, counted from the bottom left. The bottle fills a square at
    // the bottom of the picture; anything above it is room for the stopper to jump.
    float4 draw(float2 pixel) {
        float2 uv = pixel / size.x - 0.5;
        // A long lens, looking a little down.
        float3 ahead = float3(0.0, -sin(PITCH), -cos(PITCH)), above = float3(0.0, cos(PITCH), -sin(PITCH));
        float3 eye = float3(0.0, 0.47, 0.0) - ahead * 12.0;
        float3 ray = normalize(ahead * 3.62 + float3(1.0, 0.0, 0.0) * uv.x + above * uv.y);
        float4 c = floorColor(eye, ray, uv);

        // Lean by turning the view round the belly's centre.
        eye.y += 0.02;
        eye = float3(turned(eye.xy, lean), eye.z);
        eye.y -= 0.02;
        ray = float3(turned(ray.xy, lean), ray.z);

        float t = 8.8, near = 1000.0, glass = 0.0, stop = 0.0, band = 0.0;
        bool isHit = false;
        for (int i = 0; i < 96; i++) {
            float3 p = eye + ray * t;
            glass = outside(p);
            stop = plug(p);
            band = collar(p);
            float d = min(glass, min(stop, band));
            near = min(near, d);
            if (d < 0.0012) { isHit = true; break; }
            t += d * 0.9;
            if (t > 15.0) break;
        }

        if (!isHit) { // A softened outline.
            float cover = unit(1.0 - near * size.x / 4.475);
            return over(float4(outlineColor(), 1.0) * cover * 0.35, over(halo(near, uv), c));
        }

        float3 p = eye + ray * t;
        if (stop < glass && stop < band) return float4(plugColor(p, NORMAL(plug, p), ray), 1.0);
        if (band < glass) return float4(collarColor(NORMAL(collar, p), ray), 1.0);

        float3 n = NORMAL(outside, p);
        float facing = unit(-dot(n, ray));
        return over(polished(contents(p, n, ray, facing), p, n, ray, facing), c);
    }
    """
}
