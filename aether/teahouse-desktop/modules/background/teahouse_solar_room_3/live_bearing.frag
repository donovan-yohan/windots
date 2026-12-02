VARYING vec3 armPoint;
VARYING vec3 worldPoint;
VARYING vec3 worldNormal;

// Three low-cost lobes approximate fixed interior reflections, not illumination painted onto the mesh.
float panel(vec3 ray, vec3 center, vec2 spread)
{
    vec3 u = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
    vec3 v = cross(u, center);
    vec2 q = vec2(dot(ray, u), dot(ray, v)) / spread;
    return exp(-dot(q, q)) * smoothstep(0.15, 0.78, dot(ray, center));
}

float filteredGrain(float phase)
{
    return sin(phase) * (1.0 - smoothstep(0.45, 2.1, fwidth(phase)));
}

void MAIN()
{
    vec3 n = normalize(worldNormal);
    vec3 view = normalize(CAMERA_POSITION - worldPoint);
    vec3 ray = reflect(-view, n);
    vec3 lamp = normalize(vec3(-112.0, 153.0, 136.0) - worldPoint);
    vec3 window = normalize(vec3(108.0, 148.0, 33.0) - worldPoint);
    vec3 sill = normalize(vec3(-0.32, 0.21, 0.90));
    vec3 woodBounce = normalize(vec3(0.12, -0.34, 0.93));
    float upper = 0.5 + 0.5 * n.y;
    float contact = mix(0.59, 1.0, smoothstep(baseBottom, baseBottom + 2.0, armPoint.y));
    vec3 shade;
    if (surfaceKind < 1.5) {
        bool turned = surfaceKind > 0.5;
        float phase = turned ? length(armPoint.xz) * 22.0 : dot(armPoint, vec3(8.1, 3.3, 1.6));
        float grain = filteredGrain(phase) * (turned ? abs(n.y) : 1.0);
        float warm = panel(ray, lamp, vec2(0.69, 0.24 + grain * 0.012));
        float cool = panel(ray, window, vec2(0.42, 0.31));
        float edge = panel(ray, sill, vec2(0.83, 0.108));
        float bounce = panel(ray, woodBounce, vec2(0.95, 0.45));
        shade = mix(vec3(0.065, 0.058, 0.054), vec3(0.147, 0.143, 0.138), upper);
        if (turned) shade += vec3(0.025, 0.024, 0.022);
        shade += warm * vec3(0.29, 0.236, 0.176) + cool * vec3(0.27, 0.272, 0.270);
        shade += edge * vec3(0.18, 0.161, 0.142) + grain * (0.004 + 0.009 * warm);
        shade += bounce * (turned ? vec3(0.18, 0.13, 0.083) : vec3(0.12, 0.088, 0.058));
    } else {
        vec3 surface = surfaceKind < 2.5 ? vec3(0.124, 0.116, 0.108)
                       : surfaceKind < 3.5 ? vec3(0.184, 0.161, 0.137) : vec3(0.27, 0.249, 0.221);
        float lit = 0.56 * max(dot(n, lamp), 0.0) + 0.30 * upper + 0.14 * max(dot(n, sill), 0.0);
        shade = surface * (0.58 + 0.78 * lit);
        shade += vec3(0.039, 0.035, 0.029) * panel(ray, lamp, vec2(0.85, 0.58));
    }
    FRAGCOLOR = vec4(shade * contact, 1.0);
}
