/// The Metal code that draws one popover Potion: a low-poly glass bottle, ray-marched
/// as a solid, with light moving inside the liquid.
///
/// It's compiled when the app runs rather than by Xcode, so building the app and its
/// scripts doesn't need Xcode's separate Metal toolchain download.
enum PotionShader {
    /// The whole source, ready to compile.
    static let source = """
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
        float2 unused;
    \(body)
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

    /// The drawing itself. The bottle is about 2 units wide, its belly centred on the
    /// origin, with y up.
    private static let body = """
    #define SHADOW palette[0].rgb
    #define DEEP palette[1].rgb
    #define BODY palette[2].rgb
    #define LIGHT palette[3].rgb
    #define GLOW palette[4].rgb
    #define SURFACE palette[5].rgb
    #define RIM palette[6].rgb
    #define GLINT palette[7].rgb
    #define SUN float3(-0.50, 0.68, 0.54)
    #define WHITE float3(1.0, 1.0, 1.0)
    #define NORMAL(shape, p) normalize(float3( \\
        shape(p + float3(0.002, 0.0, 0.0)) - shape(p - float3(0.002, 0.0, 0.0)), \\
        shape(p + float3(0.0, 0.002, 0.0)) - shape(p - float3(0.0, 0.002, 0.0)), \\
        shape(p + float3(0.0, 0.0, 0.002)) - shape(p - float3(0.0, 0.0, 0.002))))

    // MARK: Helpers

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

    // MARK: Shapes, as distances

    // Folds the circle into one of n flat sides: x is the distance out, y along the side.
    float2 side(float2 p, float n, float angle) {
        float wedge = 6.2831853 / n;
        float a = atan2(p.y, p.x) + angle;
        a = a - wedge * floor(a / wedge) - 0.5 * wedge;
        return length(p) * float2(cos(a), sin(a));
    }

    // The belly's four stacked bands of faces, shrunk by the glass thickness.
    float belly(float r, float y, float glass) {
        float d = max(-0.86 - y + glass * 1.25, dot(float2(r - 1.0, y + 0.36), float2(0.796, -0.605)) + glass);
        d = max(d, dot(float2(r - 1.0, y + 0.36), float2(0.985, 0.170)) + glass);
        return max(d, dot(float2(r - 0.90, y - 0.22), float2(0.754, 0.657)) + glass);
    }

    float outside(float3 p) {
        float r = side(p.xz, 8.0, turn).x, y = p.y;
        float d = min(belly(r, y, 0.0), max(r - 0.37, abs(y - 0.95) - 0.36));
        float lip = max(max(r - 0.52, abs(y - 1.25) - 0.10), dot(float2(r - 0.52, y - 1.29), float2(0.6, 0.8)));
        return min(d, lip);
    }

    float inside(float3 p) {
        float r = side(p.xz, 8.0, turn).x;
        return min(belly(r, p.y, 0.085), max(r - 0.27, abs(p.y - 1.0) - 0.6));
    }

    float collar(float3 p) {
        float r = side(p.xz, 8.0, turn).x, y = abs(p.y - 0.93);
        return max(max(r - 0.475, y - 0.075), dot(float2(r - 0.475, y - 0.04), float2(0.707, 0.707)));
    }

    float3 inStopper(float3 p) {
        p -= float3(stopper.x, 1.42 + stopper.y, stopper.w);
        return float3(turned(p.xy, stopper.z), p.z);
    }

    float gem(float3 p) {
        p = inStopper(p);
        float r = side(p.xz, 6.0, turn + 0.3).x, y = p.y - 0.19;
        float d = max(dot(float2(r - 0.37, y), float2(0.80, 0.60)), dot(float2(r - 0.37, y), float2(0.86, -0.51)));
        d = max(d, max(y - 0.30, -0.36 - y));
        return min(d, max(r - 0.235, abs(p.y + 0.12) - 0.22));
    }

    // How close a point on the glass is to an edge between two faces.
    float seam(float3 p) {
        float2 q = side(p.xz, 8.0, turn);
        float r = q.x, y = p.y;
        float upright = r * 0.41421 - abs(q.y);
        if (y >= 0.74) return upright;
        float a = abs(-0.86 - y);
        float b = abs(dot(float2(r - 1.0, y + 0.36), float2(0.796, -0.605)));
        float c = abs(dot(float2(r - 1.0, y + 0.36), float2(0.985, 0.170)));
        float d = abs(dot(float2(r - 0.90, y - 0.22), float2(0.754, 0.657)));
        // The point is on the nearest band, so the second nearest gives the edge.
        float second = max(min(a, b), min(c, d));
        second = min(second, min(max(a, b), max(c, d)));
        return min(upright, second);
    }

    // A different number for each face of the belly.
    float face(float3 p) {
        float band = p.y < -0.36 ? 17.0 : (p.y < 0.22 ? 0.0 : 31.0);
        return floor((atan2(p.z, p.x) + turn) / 0.7853982) + band;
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

    float3 chrome(float3 n, float3 ray) {
        float3 r = reflect(ray, n);
        float y = r.y + 0.10 + sin(r.x * 3.0 + 0.6) * 0.035;
        float3 sky = mix(float3(1.0, 0.97, 0.98), mix(BODY, GLINT, 0.62), ramp(0.0, 0.30, y));
        sky = mix(sky, mix(DEEP, SHADOW, 0.45), ramp(0.28, 0.95, y));
        float3 ground = mix(SHADOW * 0.55, mix(BODY, GLOW * 0.6, 0.35), ramp(0.0, -0.28, y));
        ground = mix(ground, mix(LIGHT, WHITE, 0.45), ramp(-0.25, -0.85, y));
        float3 c = mix(ground, sky, ramp(-0.012, 0.012, y)) + window(r) * 0.9;
        return c + GLINT * pow(1.0 - unit(dot(n, -ray)), 3.0) * 0.35;
    }

    float3 gemColor(float3 p, float3 n, float3 ray) {
        float3 q = inStopper(p);
        float2 s = side(q.xz, 6.0, turn + 0.3);
        float y = q.y - 0.19;
        float facet = random(floor((atan2(q.z, q.x) + turn + 0.3) / 1.0471976)
            + (y > 0.0 ? 0.0 : 11.0) + (y > 0.297 ? 23.0 : 0.0));
        float3 tint = y > 0.0 ? mix(DEEP, BODY, facet * 0.8) : mix(LIGHT, BODY, facet * 0.7);
        float3 c = mix(chrome(n, ray), tint, 0.55) * (0.80 + 0.42 * facet);
        float edge = min(min(s.x * 0.57735 - abs(s.y), abs(y) * 0.8), abs(y - 0.30));
        float line = ramp(0.016, 0.004, edge) * (y > -0.30 ? 0.8 : 0.0);
        return mix(c, mix(GLINT, WHITE, 0.6), line);
    }

    // MARK: Effects. Each adds up the light along the ray from `from`.

    // Curtains of light turning round the bottle.
    float3 aurora(float3 from, float3 ray, float far, float3 up) {
        float3 light = float3(0.0, 0.0, 0.0);
        float stride = far / 16.0;
        for (int i = 0; i < 16; i++) {
            float3 q = from + ray * stride * (float(i) + 0.5);
            float y = dot(q, up), r = length(q.xz);
            float wave = atan2(q.z, q.x) * 2.0 + y * 3.4 - time * 0.55 + sin(y * 4.0 + time * 0.6) * 0.7;
            float wide = pow(0.5 + 0.5 * sin(wave), 9.0) * ramp(0.10, 0.30, r) * ramp(0.95, 0.55, r);
            float thin = pow(0.5 + 0.5 * sin(wave + 2.6 - y * 6.0 + time * 0.9), 14.0) * ramp(0.75, 0.35, r);
            light += (mix(BODY, LIGHT, ramp(-0.6, 0.5, y)) * wide * 2.6 + GLINT * thin * 2.0) * stride;
        }
        return light / (1.0 + 0.55 * max(light.x, max(light.y, light.z)));
    }

    // Small lights circling a bright core, each with a tail.
    float3 orbs(float3 from, float3 ray, float far) {
        float3 light = float3(0.0, 0.0, 0.0);
        float middle = (surface - 0.72) * 0.5, radius = min(0.52, 0.18 + (surface + 0.75) * 0.32);
        for (int k = 0; k < 5; k++) {
            float orb = float(k);
            float3 tint = orb < 1.5 ? GLINT : (orb < 3.5 ? BODY : LIGHT);
            for (int j = 0; j < 7; j++) {
                float t = time * (0.55 + 0.12 * orb) - float(j) * 0.085 + orb * 1.2566;
                float height = (surface + 0.72) * 0.34 * sin(t * 0.8 + orb * 2.1);
                float3 v = float3(cos(t) * radius, middle + height, sin(t) * radius) - from;
                float3 miss = v - ray * clamp(dot(v, ray), 0.0, far);
                float fade = 1.0 - float(j) / 7.0;
                float size = j == 0 ? 0.0036 : 0.0021;
                light += mix(tint, WHITE, j == 0 ? 0.35 : 0.0) * fade * fade * size / (dot(miss, miss) + 0.0011);
            }
        }
        float3 v = float3(0.0, middle, 0.0) - from;
        float3 miss = v - ray * clamp(dot(v, ray), 0.0, far);
        light += mix(GLOW, GLINT, 0.4) * 0.050 / (dot(miss, miss) + 0.09);
        return light / (1.0 + 0.42 * max(light.x, max(light.y, light.z)));
    }

    // Two random numbers for the triangle that `v` falls in, on a sheet of them.
    float2 triangle(float2 v) {
        float2 i = floor(v + (v.x + v.y) * 0.36603);
        float2 f = v - i + (i.x + i.y) * 0.21132;
        float id = i.x * 7.13 + i.y * 31.7 + (f.x >= f.y ? 3.71 : 0.0);
        return float2(random(id), random(id + 9.2));
    }

    // Sheets of glinting triangles hanging at three depths.
    float3 crystal(float3 from, float3 ray, float far, float3 up) {
        float3 light = float3(0.0, 0.0, 0.0);
        for (int k = 0; k < 3; k++) {
            float sheet = float(k);
            float z = (0.42 - sheet * 0.42 - from.z) / min(ray.z, -0.05);
            if (z < 0.0 || z > far) continue;
            float3 q = from + ray * z;
            float2 v = float2(q.x, dot(q, up) - time * 0.045 * (1.0 + sheet * 0.5));
            float2 seed = triangle(v * (4.6 - sheet * 0.7) + sheet * 3.3);
            float glint = pow(0.5 + 0.5 * sin(time * (0.7 + seed.y * 0.8) + seed.x * 6.283), 3.0);
            float3 tint = seed.y < 0.33 ? BODY : (seed.y < 0.66 ? GLINT : LIGHT);
            light += tint * (glint * 0.85 + 0.05) * (1.0 - sheet * 0.22);
        }
        return light;
    }

    // The liquid from where the ray enters it to `far` along the ray. `end` is where the
    // ray reaches the far glass, and `n` the near glass's normal.
    float3 liquid(float3 from, float far, float3 end, float3 n, float3 ray, float3 up) {
        float height = unit((dot(from + ray * far * 0.5, up) + 0.75) / 1.25);
        float3 c = mix(SHADOW, DEEP, ramp(0.0, 0.45, height));
        c = mix(c, BODY, ramp(0.35, 1.0, height) * 0.55) * mix(0.72, 1.05, exp(-far * 0.35));
        // Low is a slow, soft glow.
        float beat = 1.0 + 0.45 * unit(low) * sin(time * 1.5);
        if (effect < 0.5) {
            c += aurora(from, ray, far, up) * beat;
        } else if (effect < 1.5) {
            c = c * 0.80 + orbs(from, ray, far) * beat;
        } else {
            c = c * 0.80 + crystal(from, ray, far, up) * 0.80 * beat;
        }
        c *= mix(0.70, 1.10, ramp(-0.7, 0.8, dot(n, SUN))) * (0.93 + 0.14 * random(face(from * 1.02) + 4.0));
        float lit = unit(dot(normalize(end + float3(0.0, 0.05, 0.0)), normalize(float3(0.46, -0.60, 0.18))));
        return c + mix(GLOW, GLINT, 0.45) * ramp(0.70, 1.0, lit) * 0.38;
    }

    // The liquid's top, made of triangles that a tap ripples.
    float3 liquidTop(float3 p) {
        float2 v = p.xz * 3.1;
        float2 seed = triangle(v);
        float ring = sin(length(floor(v * 2.0) / 2.0) * 3.6 - time * 9.0) * ripple;
        float shimmer = 0.5 + 0.5 * sin(time * (0.6 + seed.y * 0.7) + seed.x * 6.283);
        float bright = shimmer * 0.75 + ring * 0.6 + ramp(-0.9, 0.9, p.x * 0.55 - p.z * 0.75) * 0.30;
        float3 c = mix(SURFACE * 0.86, mix(SURFACE, WHITE, 0.42), unit(bright));
        return mix(c, WHITE, ramp(0.045, 0.015, -inside(p)) * 0.55);
    }

    // MARK: Putting it together

    float3 dimmed(float3 c) { return mix(c, WHITE * grey(c), isStale * 0.88); }

    // The soft shadow, and the light the liquid throws beside it.
    float4 floorColor(float3 eye, float3 ray, float2 uv) {
        float2 g = (eye + ray * ((-0.88 - eye.y) / ray.y)).xz;
        float2 q = g - float2(0.07, -0.02);
        float edge = ramp(0.5, 0.43, abs(uv.x)) * ramp(0.5, 0.43, abs(uv.y));
        float shade = 0.40 * exp(-dot(q, q) * 1.75) * ramp(0.5, 0.36, abs(uv.x)) * ramp(0.5, 0.44, abs(uv.y));
        shade = (shade + 0.36 * ramp(0.95, 0.25, length(g))) * mix(0.62, 1.25, isDark);
        float4 c = float4(mix(float3(0.20, 0.12, 0.10), WHITE * 0.0, isDark) * shade, shade);

        float2 k = turned(g - float2(0.62, -0.30), 0.35) * float2(1.25, 2.0);
        float light = exp(-dot(k, k) * 2.6) * ramp(0.5, 0.40, uv.x) * hasLiquid * (1.0 - isStale * 0.8);
        c = over(float4(mix(GLOW, BODY, ramp(0.2, 0.9, g.x)) * light * 0.62, light * mix(0.5, 0.42, isDark)), c);

        float2 fallen = g - stopper.xw;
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
            float3 tint = mix(RIM, GLINT, ramp(-0.7, 0.7, dot(n, normalize(float3(0.6, -0.8, 0.0)))));
            float3 c = mix(glass, tint, 0.45 + 0.35 * lit);
            float low = ramp(0.2, 0.95, dot(n, normalize(float3(0.70, -0.62, 0.2))));
            c = mix(c, mix(GLINT, WHITE, 0.5), low * lit * 0.65);
            c = mix(c, WHITE, ramp(0.2, 0.9, dot(n, SUN)) * 0.35);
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
            float step = -inside(q + d * far);
            if (step < 0.0015) break;
            far += max(step * 0.92, 0.004);
        }
        float3 end = q + d * far;
        float toTop = (surface - dot(q, up)) / dot(d, up);

        if (isWet) {
            float3 c = liquid(q, toTop > 0.0 ? min(toTop, far) : far, end, n, d, up);
            // A bright line where the liquid's top meets the glass.
            c = mix(c, mix(SURFACE, WHITE, 0.55), ramp(0.055, 0.0, surface - dot(q, up)) * 0.85);
            return float4(c, 1.0);
        }

        float gemAt = 0.0, gemNear = 1000.0;
        for (int i = 0; i < 24; i++) {
            gemNear = gem(q + d * gemAt);
            if (gemNear < 0.003 || gemAt > far) break;
            gemAt += gemNear;
        }
        if (gemNear < 0.003 && gemAt < far) {
            float3 g = q + d * gemAt;
            return float4(gemColor(g, NORMAL(gem, g), d) * 0.92, 1.0);
        }
        if (hasLiquid > 0.5 && toTop > -0.02 && toTop < far + 0.06) {
            return over(float4(glass, 1.0) * 0.04, float4(liquidTop(q + d * toTop), 1.0));
        }

        // Air, then the far glass.
        float3 back = NORMAL(inside, end);
        float rim = pow(1.0 - unit(abs(dot(back, d))), 2.4);
        float glow = hasLiquid * ramp(0.75, 0.0, end.y - surface) * 0.30;
        float3 c = mix(mix(glass, WHITE, 0.35), SURFACE, glow);
        c = mix(c, mix(RIM, GLINT, end.x * 0.5 + 0.5), 0.5 * rim);
        float alpha = 0.10 + 0.30 * rim + glow * 0.45 + window(reflect(d, -back)) * 0.16;
        return float4(c, 1.0) * unit(alpha);
    }

    // The colour at a pixel, counted from the bottom left. The bottle fills a square at
    // the bottom of the picture; anything above it is room for the stopper to jump.
    float4 draw(float2 pixel) {
        float2 uv = pixel / size.x - 0.5;
        // A long lens, looking a little down.
        float pitch = 0.235;
        float3 ahead = float3(0.0, -sin(pitch), -cos(pitch)), above = float3(0.0, cos(pitch), -sin(pitch));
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
            stop = gem(p);
            band = collar(p);
            float d = min(glass, min(stop, band));
            near = min(near, d);
            if (d < 0.0012) { isHit = true; break; }
            t += d * 0.9;
            if (t > 15.0) break;
        }

        if (!isHit) { // A halo in the dark, and a softened outline.
            float halo = exp(-near * 7.0) * 0.20 * isDark * hasLiquid * (1.0 - isStale) * ramp(0.5, 0.30, length(uv));
            c = over(float4(mix(BODY, GLOW, ramp(0.1, -0.25, uv.y)), 1.0) * halo, c);
            float cover = unit(1.0 - near * size.x / 4.475);
            return over(float4(mix(mix(DEEP, WHITE * 0.6, 0.4), RIM, isDark), 1.0) * cover * 0.35, c);
        }

        float3 p = eye + ray * t;
        if (stop < glass && stop < band) return float4(dimmed(gemColor(p, NORMAL(gem, p), ray)), 1.0);
        if (band < glass) return float4(dimmed(chrome(NORMAL(collar, p), ray)), 1.0);

        float3 n = NORMAL(outside, p);
        float facing = unit(-dot(n, ray));
        float4 b = contents(p, n, ray, facing);
        // The thick base catches light.
        b = over(float4(mix(GLINT, WHITE, 0.4), 1.0) * ramp(-0.62, -0.80, p.y) * 0.26, b);
        // A soft line inside the outline, so the shape holds on white and on black.
        float3 line = mix(mix(DEEP, float3(0.45, 0.45, 0.62), 0.45), mix(RIM, GLINT, ramp(0.5, -0.6, p.y)), isDark);
        b = over(float4(line, 1.0) * ramp(0.70, 1.0, 1.0 - facing) * mix(0.72, 0.42, isDark), b);
        // Bright cut edges, then reflections.
        float3 cut = mix(mix(WHITE, RIM, 0.35), GLINT, ramp(0.3, -0.7, p.y) * 0.6);
        b = over(float4(cut, 1.0) * ramp(0.019, 0.005, seam(p)) * mix(0.80, 0.62, isDark), b);
        float3 r = reflect(ray, n);
        float shine = window(r) * 0.20 + ramp(0.45, 0.95, dot(n, SUN)) * 0.16 + random(face(p)) * 0.06;
        shine = shine * 0.95 + strip(r) * 0.18 + (0.035 + 0.965 * pow(1.0 - facing, 4.2)) * 0.20;
        b = over(float4(1.0, 1.0, 1.0, 1.0) * unit(shine) * (1.0 - isStale * 0.35), b);
        b = float4(mix(b.rgb, grey(b.rgb) * float3(0.97, 0.98, 1.04), isStale * 0.88), b.a);
        return over(b, c);
    }
    """
}
