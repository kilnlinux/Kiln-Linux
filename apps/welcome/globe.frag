// Mars as a lit 3D sphere, drawn per pixel from an equirectangular map.
// centerLon/centerLat (radians) choose the point facing the viewer.
#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float centerLon;
    float centerLat;
};
layout(binding = 1) uniform sampler2D map;

const float PI = 3.14159265;
const float R = 0.9;                 // sphere radius; the rest is atmosphere
const vec3 SUN = vec3(-0.78, 0.38, 0.50);   // from the left: the night side faces away from the text

void main() {
    vec2 p = (qt_TexCoord0 * 2.0 - 1.0) * vec2(1.0, -1.0) / R;
    float r2 = dot(p, p);
    vec3 glow = vec3(1.0, 0.52, 0.28);
    vec3 sun = normalize(SUN);
    if (r2 > 1.0) {
        // Thin dusty atmosphere around the limb, brighter on the sunlit side.
        float d = sqrt(r2) - 1.0;
        float lit = clamp(dot(normalize(vec3(p, 0.0)), sun) * 0.8 + 0.4, 0.0, 1.0);
        float a = exp(-d * 38.0) * 0.55 * lit;
        fragColor = vec4(glow * a, a) * qt_Opacity;
        return;
    }
    vec3 n = vec3(p, sqrt(1.0 - r2));          // view space: x right, y up, z to viewer
    float cl = cos(centerLat), sl = sin(centerLat);
    vec3 q = vec3(n.x, n.y * cl + n.z * sl, -n.y * sl + n.z * cl);
    float co = cos(centerLon), so = sin(centerLon);
    vec3 w = vec3(q.x * co + q.z * so, q.y, -q.x * so + q.z * co);

    float u = atan(w.x, w.z) / (2.0 * PI) + 0.5;
    float v = 0.5 - asin(clamp(w.y, -1.0, 1.0)) / PI;
    // Gradients from an unwrapped u, so the date line shows no seam.
    vec2 dx = dFdx(vec2(u, v)), dy = dFdy(vec2(u, v));
    dx.x -= round(dx.x); dy.x -= round(dy.x);
    vec3 albedo = textureGrad(map, vec2(u, v), dx, dy).rgb;

    float diffuse = max(dot(n, sun), 0.0);
    float light = 0.02 + 1.2 * pow(diffuse, 0.9);
    float rim = pow(1.0 - n.z, 3.0);
    vec3 col = albedo * light + glow * rim * 0.35 * smoothstep(-0.2, 0.6, dot(n, sun));
    float edge = smoothstep(1.0, 0.985, sqrt(r2));   // antialiased limb
    fragColor = vec4(col, 1.0) * edge * qt_Opacity;
}
