VARYING vec3 armPoint;
VARYING vec3 worldPoint;
VARYING vec3 worldNormal;

// Soft reflections of fixed room sources, evaluated from the moving mesh normal.
// The warm key is long and narrow; the broad window return is weaker and neutral.
float reflectedPanel(vec3 ray, vec3 center, vec2 spread)
{
    vec3 along = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
    vec3 across = cross(along, center);
    vec2 p = vec2(dot(ray, along), dot(ray, across)) / spread;
    return exp(-dot(p, p)) * smoothstep(0.0, 0.55, dot(ray, center));
}

void MAIN()
{
    vec3 n = normalize(worldNormal);
    vec3 v = normalize(CAMERA_POSITION - worldPoint);
    vec3 ray = reflect(-v, n);
    float upper = n.y * 0.5 + 0.5;
    float grazing = pow(1.0 - clamp(dot(n,v), 0.0, 1.0), 3.0);
    vec3 key = normalize(vec3(-0.70, 0.63, 0.47));
    vec3 window = normalize(vec3(0.66, 0.72, -0.28));

    vec3 shade;
    if (surfaceKind < 0.5) {
        // Subtle circumferential tool grain in object space. Fade below pixel resolution.
        float phase = dot(armPoint, vec3(10.7, 1.7, 2.3));
        float grain = sin(phase) * (1.0 - smoothstep(0.45, 2.0, fwidth(phase)));
        float lamp = reflectedPanel(ray, key, vec2(0.82, 0.37 + grain * 0.023));
        float fill = reflectedPanel(ray, window, vec2(0.74, 0.46));
        shade = mix(vec3(0.09, 0.084, 0.078), vec3(0.204, 0.196, 0.184), upper);
        shade += lamp * vec3(0.43, 0.367, 0.294) + fill * vec3(0.205, 0.202, 0.19);
        shade += grazing * vec3(0.038, 0.036, 0.033);
    } else {
        float light = 0.60 * max(0.0, dot(n, key)) + 0.40 * upper;
        float sheen = reflectedPanel(ray, key, vec2(0.95, 0.65));
        // Graphite headshell and rubber stay matte; the cartridge has its own warm molded finish.
        vec3 body = surfaceKind < 1.5 ? vec3(0.158, 0.148, 0.135) : vec3(0.199, 0.173, 0.144);
        shade = body * (0.56 + 0.78 * light) + vec3(0.066, 0.058, 0.049) * sheen;
        shade += 0.025 * grazing;
    }
    FRAGCOLOR = vec4(shade, 1.0);
}
