/// The low-poly style: a bottle cut from flat faces, with a faceted gem for a stopper.
extension PotionShader {
    /// Its shapes, colours and effects, which `drawing` calls by name.
    static let lowPoly = """
    #define SHADOW palette[0].rgb
    #define DEEP palette[1].rgb
    #define BODY palette[2].rgb
    #define LIGHT palette[3].rgb
    #define GLOW palette[4].rgb
    #define SURFACE palette[5].rgb
    #define RIM palette[6].rgb
    #define GLINT palette[7].rgb
    #define TALL_FOOT 0.792

    // MARK: Shapes, as distances

    // Folds the circle into one of n flat sides: x is the distance out, y along the side.
    float2 side(float2 p, float n, float angle) {
        float wedge = 6.2831853 / n;
        float a = atan2(p.y, p.x) + angle;
        a = a - wedge * floor(a / wedge) - 0.5 * wedge;
        return length(p) * float2(cos(a), sin(a));
    }

    // One more flat band of the belly: keeps the nearest and second nearest faces' distances,
    // and which band is nearest.
    float3 joined(float3 m, float d, float id) {
        if (d > m.x) return float3(d, m.x, id);
        return float3(m.x, max(m.y, d), m.z);
    }

    // The distance from a flat face with normal `n` that passes through (r0, y0).
    float slope(float r, float y, float r0, float y0, float2 n) {
        return dot(float2(r - r0, y - y0), n);
    }

    // The 5h bottle's belly, shrunk by the glass thickness.
    float3 flask(float r, float y, float glass) {
        float3 m = float3(-0.86 - y + glass * 1.25, -1000.0, 17.0);
        m = joined(m, slope(r, y, 1.0, -0.36, float2(0.796, -0.605)) + glass, 17.0);
        m = joined(m, slope(r, y, 1.0, -0.36, float2(0.985, 0.170)) + glass, 0.0);
        return joined(m, slope(r, y, 0.90, 0.22, float2(0.754, 0.657)) + glass, 31.0);
    }

    // The 7d bottle's, narrow at the foot with high shoulders.
    float3 decanter(float r, float y, float glass) {
        float3 m = float3(-0.86 - y + glass * 2.6, -1000.0, 17.0);
        m = joined(m, slope(r, y, 0.52, -0.64, float2(0.80, -0.60)) + glass, 17.0);
        m = joined(m, slope(r, y, 0.52, -0.64, float2(0.977, -0.214)) + glass, 0.0);
        m = joined(m, slope(r, y, 0.745, 0.39, float2(0.90, 0.436)) + glass, 11.0);
        return joined(m, slope(r, y, 0.66, 0.565, float2(0.52, 0.854)) + glass, 31.0);
    }

    float3 belly(float r, float y, float glass) {
        return isTall < 0.5 ? flask(r, y, glass) : decanter(r, y, glass * 0.8);
    }

    float sides() { return isTall < 0.5 ? 8.0 : 7.0; }

    float outside(float3 p) {
        float d = belly(side(p.xz, sides(), turn).x, p.y, 0.0).x;
        p = onNeck(p);
        float r = side(p.xz, sides(), turn).x, y = p.y;
        float lip = max(max(r - 0.52, abs(y - 1.25) - 0.10), dot(float2(r - 0.52, y - 1.29), float2(0.6, 0.8)));
        return min(d, min(lip, max(r - 0.37, abs(y - 0.95) - 0.36)) * neckScale());
    }

    float inside(float3 p) {
        float d = belly(side(p.xz, sides(), turn).x, p.y, 0.085).x;
        p = onNeck(p);
        return min(d, max(side(p.xz, sides(), turn).x - 0.27, abs(p.y - 0.95) - 0.55) * neckScale());
    }

    float collar(float3 p) {
        p = onNeck(p);
        float r = side(p.xz, sides(), turn).x, y = abs(p.y - 0.93);
        return max(max(r - 0.475, y - 0.075), dot(float2(r - 0.475, y - 0.04), float2(0.707, 0.707))) * neckScale();
    }

    // The top of the stopper's gem. The tall bottle's is a spire.
    float gemTop() { return isTall < 0.5 ? 0.30 : 0.74; }

    // The stopper: a cut gem on a peg.
    float plug(float3 p) {
        p = inStopper(p);
        float r = side(p.xz, 6.0, turn + 0.3).x, y = p.y - 0.19;
        float2 upper = isTall < 0.5 ? float2(0.80, 0.60) : float2(0.925, 0.38);
        float d = max(dot(float2(r - 0.37, y), upper), dot(float2(r - 0.37, y), float2(0.86, -0.51)));
        d = max(d, max(y - gemTop(), -0.36 - y));
        return min(d, max(r - 0.235, abs(p.y + 0.12) - 0.22)) * neckScale();
    }

    // How close a point on the glass is to an edge between two faces.
    float seam(float3 p) {
        float2 q = side(p.xz, sides(), turn);
        float3 m = belly(q.x, p.y, 0.0);
        float upright = q.x * tan(3.1415927 / sides()) - abs(q.y);
        return m.x < 0.02 ? min(upright, -m.y) : upright;
    }

    // A different number for each face of the belly.
    float face(float3 p) {
        float around = floor((atan2(p.z, p.x) + turn) * sides() / 6.2831853);
        return around + belly(side(p.xz, sides(), turn).x, p.y, 0.0).z;
    }

    // MARK: Colours

    float3 dimmed(float3 c) { return mix(c, WHITE * grey(c), isStale * 0.88); }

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

    float3 plugColor(float3 p, float3 n, float3 ray) {
        float3 q = inStopper(p);
        float2 s = side(q.xz, 6.0, turn + 0.3);
        float y = q.y - 0.19;
        float facet = random(floor((atan2(q.z, q.x) + turn + 0.3) / 1.0471976)
            + (y > 0.0 ? 0.0 : 11.0) + (y > gemTop() - 0.003 ? 23.0 : 0.0));
        float3 tint = y > 0.0 ? mix(DEEP, BODY, facet * 0.8) : mix(LIGHT, BODY, facet * 0.7);
        float3 c = mix(chrome(n, ray), tint, 0.55) * (0.80 + 0.42 * facet);
        float edge = min(min(s.x * 0.57735 - abs(s.y), abs(y) * 0.8), abs(y - gemTop()));
        float line = ramp(0.016, 0.004, edge) * (y > -0.30 ? 0.8 : 0.0);
        return dimmed(mix(c, mix(GLINT, WHITE, 0.6), line));
    }

    float3 collarColor(float3 n, float3 ray) { return dimmed(chrome(n, ray)); }

    // MARK: Effects. Each adds up the light along the ray from `from`.

    float girth() { return isTall < 0.5 ? 1.0 : 0.74; }

    // Curtains of light turning round the bottle.
    float3 aurora(float3 from, float3 ray, float far, float3 up) {
        float3 light = float3(0.0, 0.0, 0.0);
        float stride = far / 16.0;
        for (int i = 0; i < 16; i++) {
            float3 q = from + ray * stride * (float(i) + 0.5);
            float y = dot(q, up), r = length(q.xz) / girth();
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
        float middle = (surface - 0.72) * 0.5, radius = min(0.52, 0.18 + (surface + 0.75) * 0.32) * girth();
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
        float height = unit((dot(from + ray * far * 0.5, up) + 0.75) / (isTall < 0.5 ? 1.25 : 1.41));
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
        c += mix(GLOW, GLINT, 0.45) * ramp(0.70, 1.0, lit) * 0.38;
        // A bright line where the liquid's top meets the glass.
        return mix(c, mix(SURFACE, WHITE, 0.55), ramp(0.055, 0.0, surface - dot(from, up)) * 0.85);
    }

    // The liquid's top, made of triangles that a tap ripples.
    float3 liquidTop(float3 p, float3 ray, float3 up) {
        float2 v = p.xz * 3.1;
        float2 seed = triangle(v);
        float ring = sin(length(floor(v * 2.0) / 2.0) * 3.6 - time * 9.0) * ripple;
        float shimmer = 0.5 + 0.5 * sin(time * (0.6 + seed.y * 0.7) + seed.x * 6.283);
        float bright = shimmer * 0.75 + ring * 0.6 + ramp(-0.9, 0.9, p.x * 0.55 - p.z * 0.75) * 0.30;
        float3 c = mix(SURFACE * 0.86, mix(SURFACE, WHITE, 0.42), unit(bright));
        return mix(c, WHITE, ramp(0.045, 0.015, -inside(p)) * 0.55);
    }

    // MARK: Glass

    float3 thrownLight(float2 g) { return mix(GLOW, BODY, ramp(0.2, 0.9, g.x)); }

    float3 outlineColor() { return mix(mix(DEEP, WHITE * 0.6, 0.4), RIM, isDark); }

    // A glow round the bottle in the dark.
    float4 halo(float near, float2 uv) {
        float light = exp(-near * 7.0) * 0.20 * isDark * hasLiquid * (1.0 - isStale) * ramp(0.5, 0.30, length(uv));
        return float4(mix(BODY, GLOW, ramp(0.1, -0.25, uv.y)), 1.0) * light;
    }

    float3 thickGlass(float3 glass, float3 n, float lit) {
        float3 tint = mix(RIM, GLINT, ramp(-0.7, 0.7, dot(n, normalize(float3(0.6, -0.8, 0.0)))));
        float3 c = mix(glass, tint, 0.45 + 0.35 * lit);
        float below = ramp(0.2, 0.95, dot(n, normalize(float3(0.70, -0.62, 0.2))));
        return mix(c, mix(GLINT, WHITE, 0.5), below * lit * 0.65);
    }

    float3 farGlass(float3 c, float3 end, float glow, float rim) {
        return mix(mix(c, SURFACE, glow), mix(RIM, GLINT, end.x * 0.5 + 0.5), 0.5 * rim);
    }

    // The glass itself, over what's seen through it.
    float4 polished(float4 b, float3 p, float3 n, float3 ray, float facing) {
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
        return float4(mix(b.rgb, grey(b.rgb) * float3(0.97, 0.98, 1.04), isStale * 0.88), b.a);
    }
    """
}
