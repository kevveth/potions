/// The smooth style: a round, blown-glass bottle with a gold ring and a cork.
extension PotionShader {
    /// Its shapes, colours and effects, which `drawing` calls by name.
    static let smooth = """
    #define DEEP palette[0].rgb
    #define BODY palette[1].rgb
    #define LIGHT palette[2].rgb
    #define GLINT palette[3].rgb
    #define TALL_FOOT 0.74

    // MARK: Shapes, as distances

    // The nearer of two shapes, melted together where they meet.
    float blend(float a, float b, float k) {
        float h = max(k - abs(a - b), 0.0) / k;
        return min(a, b) - h * h * k * 0.25;
    }

    float roundedBox(float2 p, float2 extent, float r) {
        float2 q = abs(p) - extent + r;
        return length(max(q, float2(0.0, 0.0))) + min(max(q.x, q.y), 0.0) - r;
    }

    // The 5h bottle's belly: a ball with a flattened base.
    float ball(float2 q, float radius, float base, float k) {
        return -blend(radius - length(q * float2(1.0, 1.05)), base + q.y, k);
    }

    // The 7d bottle's: a tall, rounded block that widens toward the shoulders.
    float block(float2 q, float glass, float base) {
        float y = q.y + 0.10;
        float2 extent = float2(0.655 - glass, 0.76 - glass - base * 0.5);
        return roundedBox(float2(q.x / (1.0 + 0.20 * y), y - base * 0.5), extent, 0.34 - glass * 0.6) * 0.86;
    }

    float outside(float3 p) {
        float2 q = float2(length(p.xz), p.y);
        float belly = isTall < 0.5 ? ball(q, 1.0, 0.84, 0.34) : block(q, 0.0, 0.0);
        p = onNeck(p);
        q = float2(length(p.xz), p.y);
        float k = neckScale();
        float d = blend(belly, roundedBox(q - float2(0.0, 0.9), float2(0.385, 0.42), 0.05) * k, 0.30 * k);
        float lip = length((q - float2(0.37, 1.25)) * float2(0.92, 1.0)) - 0.125;
        return blend(d, lip * k, 0.07 * k);
    }

    float inside(float3 p) {
        float2 q = float2(length(p.xz), p.y);
        float belly = isTall < 0.5 ? ball(q, 0.895, 0.71, 0.42) : block(q, 0.085, 0.07);
        p = onNeck(p);
        q = float2(length(p.xz), p.y);
        float k = neckScale();
        return blend(belly, roundedBox(q - float2(0.0, 1.0), float2(0.275, 0.6), 0.04) * k, 0.24 * k);
    }

    // The gold ring round the neck.
    float collar(float3 p) {
        p = onNeck(p);
        float2 q = float2(length(p.xz), p.y) - float2(0.425, 0.955);
        return (length(q * float2(1.0, 0.82)) - 0.074) * neckScale();
    }

    // The stopper: a cork, wider at the top.
    float plug(float3 p) {
        p = inStopper(p);
        float width = 0.315 + 0.075 * unit((p.y + 0.3) / 0.6);
        return roundedBox(float2(length(p.xz), p.y), float2(width, 0.33), 0.1) * 0.94 * neckScale();
    }

    // MARK: Colours

    // A repeatable "random" number for each point of a grid.
    float speck(float3 p) {
        p = fract(p * 0.3183 + 0.1) * 17.0;
        return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
    }

    float3 plugColor(float3 p, float3 n, float3 ray) {
        float3 q = inStopper(p) * 7.0;
        float3 cell = floor(q);
        float3 middle = float3(speck(cell + 1.0), speck(cell + 7.0), speck(cell + 5.0)) - 0.5;
        float pit = speck(cell + 3.0) < 0.74 ? 0.0 : ramp(0.30, 0.16, length(fract(q) - 0.5 - middle * 0.45));

        float3 c = mix(float3(0.60, 0.33, 0.16), float3(0.98, 0.76, 0.50), unit(dot(n, SUN) * 0.6 + 0.4));
        c *= mix(float3(0.88, 0.80, 0.80), float3(1.06, 1.03, 1.0), n.y * 0.5 + 0.5);
        c = mix(c, c * float3(0.70, 0.60, 0.54), pit * 0.75);
        c += float3(1.0, 0.8, 0.55) * pow(1.0 - unit(dot(n, -ray)), 3.0) * 0.22;
        c += WHITE * pow(unit(dot(reflect(ray, n), SUN)), 18.0) * 0.12;
        // Darker where the seated cork goes into the neck.
        if (stopper.y > -0.05 && abs(stopper.x) < 0.3) {
            c *= 0.78 + 0.22 * ramp(1.28, 1.44, (p.y - stopper.y - neckHeight()) / neckScale() + 0.59);
        }
        return mix(c, WHITE * 0.62, isStale * 0.5);
    }

    float3 collarColor(float3 n, float3 ray) {
        float3 r = reflect(ray, n);
        float lit = unit(dot(n, SUN) * 0.55 + 0.45);
        float3 c = mix(float3(0.62, 0.30, 0.05), float3(1.0, 0.77, 0.26), ramp(0.1, 0.85, lit));
        c += float3(1.0, 0.93, 0.7) * window(r) * 0.75 + float3(1.0, 0.8, 0.4) * strip(r) * 0.4;
        return mix(mix(c, BODY * 0.9, 0.05 * hasLiquid), WHITE * 0.66, isStale * 0.65);
    }

    // MARK: Effects. Each adds up the light along the ray from `from`.

    float girth() { return isTall < 0.5 ? 0.95 : 0.66; }

    // Curtains of light turning round the bottle.
    float3 aurora(float3 from, float3 ray, float far, float3 up) {
        float3 light = float3(0.0, 0.0, 0.0);
        float stride = far / 16.0;
        for (int i = 0; i < 16; i++) {
            float3 q = from + ray * stride * (float(i) + 0.5);
            float y = dot(q, up), r = length(q.xz) / girth();
            float wave = atan2(q.z, q.x) * 2.0 + y * 2.6 - time * 0.5 + sin(y * 3.0 + time * 0.55) * 0.7;
            float wide = pow(0.5 + 0.5 * sin(wave), 6.0) * ramp(0.08, 0.35, r) * ramp(1.0, 0.5, r);
            float thin = pow(0.5 + 0.5 * sin(wave + 2.6 - y * 4.0 + time * 0.8), 10.0) * ramp(0.8, 0.3, r);
            light += (LIGHT * wide * 1.5 + GLINT * thin * 1.3) * stride;
        }
        return light / (1.0 + 0.65 * max(light.x, max(light.y, light.z)));
    }

    // Small lights circling the middle, each with a tail.
    float3 orbs(float3 from, float3 ray, float far) {
        float3 light = float3(0.0, 0.0, 0.0);
        float middle = (surface - 0.72) * 0.5, radius = min(0.52, 0.18 + (surface + 0.75) * 0.32) * girth();
        for (int k = 0; k < 5; k++) {
            float orb = float(k);
            for (int j = 0; j < 7; j++) {
                float t = time * (0.5 + 0.11 * orb) - float(j) * 0.085 + orb * 1.2566;
                float height = (surface + 0.72) * 0.34 * sin(t * 0.8 + orb * 2.1);
                float3 v = float3(cos(t) * radius, middle + height, sin(t) * radius) - from;
                float3 miss = v - ray * clamp(dot(v, ray), 0.0, far);
                float fade = 1.0 - float(j) / 7.0;
                float size = j == 0 ? 0.0048 : 0.0020;
                light += mix(LIGHT, GLINT, 0.55) * fade * fade * size / (dot(miss, miss) + 0.0016);
            }
        }
        return light / (1.0 + 0.5 * max(light.x, max(light.y, light.z)));
    }

    // Bubbles rising to the surface: eight of them, or three beside another effect.
    float3 withBubbles(float3 c, float3 from, float3 ray) {
        bool isAlone = effect > 2.5;
        for (int i = 0; i < 8; i++) {
            if (!isAlone && i > 2) break;
            float k = float(i) + 1.0;
            float rise = fract(time * (isAlone ? 0.10 : 0.05) * (0.7 + 0.6 * fract(k * 0.618)) + fract(k * 0.37));
            float radius = 0.028 + 0.042 * fract(k * 0.51);
            float y = mix(-0.62, surface - radius * 1.2, rise);
            if (y > surface - radius * 1.1 || surface < -0.5) continue;
            float room = isTall < 0.5 ? sqrt(max(0.0, 0.62 - y * y)) : 0.50;
            float x = (fract(k * 0.73) * 2.0 - 1.0) * room * 0.72 + sin(time * 1.7 + k) * 0.02;
            float3 o = from - float3(x, y, fract(k * 0.29) * 0.9 * room * 0.7 + 0.1);
            float b = dot(o, ray), hit = b * b - dot(o, o) + radius * radius;
            if (hit <= 0.0 || b >= 0.0) continue;
            float3 n = normalize(o - ray * (b + sqrt(hit)));
            float fade = ramp(0.0, 0.12, rise);
            c = mix(c, GLINT, (pow(1.0 - unit(-dot(n, ray)), 2.2) * 0.7 + 0.12) * fade);
            c += WHITE * ramp(0.86, 0.95, dot(n, SUN)) * 0.8 * fade;
        }
        return c;
    }

    // The liquid from where the ray enters it to `far` along the ray. `end` is where the
    // ray reaches the far glass, and `n` the near glass's normal.
    float3 liquid(float3 from, float far, float3 end, float3 n, float3 ray, float3 up) {
        // Deeper is darker.
        float depth = 1.0 - exp(-far * 1.05);
        float3 c = mix(mix(LIGHT, BODY, ramp(0.0, 0.62, depth)), DEEP, ramp(0.62, 1.0, depth) * 0.30);
        // Slow swirls.
        float3 m = from + float3(0.0, time * 0.05, 0.0);
        float swirl = sin(m.x * 2.6 + sin(m.y * 3.4 + time * 0.35) * 1.3 + m.z * 1.4);
        swirl += 0.5 * sin(m.y * 5.2 - m.x * 2.2 + time * 0.28);
        c = mix(c, LIGHT, ramp(0.25, 1.35, swirl) * 0.34);
        c = mix(c, DEEP, ramp(-0.35, -1.4, swirl) * 0.20);
        c = mix(c, DEEP, ramp(0.42, 0.06, surface - from.y) * 0.16);
        c = mix(c, DEEP, ramp(0.25, -0.80, dot(n, SUN)) * 0.60);
        float lit = unit(dot(normalize(end + float3(0.0, 0.05, 0.0)), normalize(float3(0.46, -0.60, 0.18))));
        c = mix(c, LIGHT, ramp(0.45, 1.0, lit) * 0.72) + GLINT * ramp(0.80, 1.0, lit) * 0.22;

        if (effect < 0.5) {
            c = c * 0.86 + aurora(from, ray, far, up) * 0.85;
        } else if (effect < 1.5) {
            c = c * 0.86 + orbs(from, ray, far) * 0.85;
        }
        // Low is a slow, soft glow.
        c *= 1.0 + 0.13 * unit(low) * sin(time * 1.5);
        // A bright line where the liquid's top meets the glass.
        c = mix(c, mix(LIGHT, GLINT, 0.45), ramp(0.075, 0.0, surface - dot(from, up)) * 0.75);
        return withBubbles(c, from, ray);
    }

    // The liquid's top, with small waves and the rings a tap makes.
    float3 liquidTop(float3 p, float3 ray, float3 up) {
        float3 waves = float3(cos(p.x * 6.0 + time * 2.1), 0.0, cos(p.z * 7.0 - time * 1.7)) * 0.035;
        float3 c = mix(mix(BODY, LIGHT, 0.72), GLINT, ramp(-0.7, 0.9, p.x * 0.55 - p.z * 0.75) * 0.42);
        c = mix(c, GLINT, ramp(0.07, 0.015, -inside(p)) * 0.7);
        c += WHITE * window(reflect(ray, normalize(up + waves))) * 0.35;
        float r = length(p.xz);
        return c + GLINT * sin(r * 15.0 - time * 11.0) * ripple * 0.22 * ramp(1.0, 0.2, r);
    }

    // MARK: Glass

    float3 thrownLight(float2 g) { return BODY; }

    float3 outlineColor() {
        return mix(mix(DEEP, float3(0.55, 0.5, 0.5), 0.55), float3(0.75, 0.72, 0.74), isDark);
    }

    float4 halo(float near, float2 uv) { return float4(0.0, 0.0, 0.0, 0.0); }

    float3 thickGlass(float3 glass, float3 n, float lit) {
        float3 c = mix(glass, mix(BODY, LIGHT, 0.55), lit * 0.62);
        return mix(c, GLINT, ramp(0.2, 0.95, dot(n, normalize(float3(0.70, -0.62, 0.2)))) * lit * 0.65);
    }

    float3 farGlass(float3 c, float3 end, float glow, float rim) { return mix(c, LIGHT, glow); }

    // The highlight painted on the round belly: a crescent with a dot under it. `n` is the
    // glass's normal as the viewer sees it.
    float crescent(float2 n, float y) {
        float r = length(n), a = atan2(n.y, -n.x);
        float width = mix(0.055, 0.125, ramp(0.25, 1.05, a));
        float arc = ramp(0.022, -0.02, roundedBox(float2((a - 0.70) * 0.72, r - 0.735), float2(0.36, width), width));
        float spot = ramp(0.022, -0.02, length(float2((a - 0.10) * 0.72, r - 0.745)) - 0.058);
        return max(arc * mix(0.62, 1.0, ramp(0.2, 1.1, a)), spot * 0.9) * ramp(0.70, 0.56, y);
    }

    // The tall belly's: a bar with a dot under it.
    float bar(float x, float y) {
        float tall = roundedBox(float2(x + 0.70, (y - 0.10) * 0.62), float2(0.062, 0.23), 0.062);
        float spot = roundedBox(float2(x + 0.70, (y + 0.47) * 0.62), float2(0.06, 0.06), 0.06);
        return max(ramp(0.03, -0.03, tall) * 0.85, ramp(0.03, -0.03, spot) * 0.7);
    }

    // The glass itself, over what's seen through it.
    float4 polished(float4 b, float3 p, float3 n, float3 ray, float facing) {
        // The thick base catches light.
        float3 base = mix(LIGHT, WHITE, 0.30 * (1.0 - hasLiquid));
        b = over(float4(base, 1.0) * ramp(-0.62, -0.80, p.y) * 0.26, b);
        // A soft line inside the outline, so the shape holds on white and on black.
        float lit = hasLiquid * ramp(surface + 0.5, surface - 0.1, p.y);
        float3 line = mix(mix(float3(0.52, 0.58, 0.68), DEEP, 0.55 * lit),
                          mix(float3(0.80, 0.86, 0.98), LIGHT, 0.35 * lit), isDark);
        b = over(float4(line, 1.0) * ramp(0.70, 1.0, 1.0 - facing) * mix(0.72, 0.42, isDark), b);
        // Highlights, then reflections.
        float3 r = reflect(ray, n);
        float neck = onNeck(p).y;
        float2 seen = float2(n.x, n.y * cos(PITCH) - n.z * sin(PITCH));
        float shine = isTall < 0.5 ? crescent(seen, p.y) : bar(seen.x, p.y);
        shine = max(shine, window(r) * ramp(1.08, 1.16, neck) * 0.8) * 0.95;
        shine += strip(r) * ramp(0.75, 0.5, neck) * 0.30 + (0.035 + 0.965 * pow(1.0 - facing, 4.2)) * 0.20;
        return over(float4(1.0, 1.0, 1.0, 1.0) * unit(shine) * (1.0 - isStale * 0.35), b);
    }
    """
}
