VARYING vec2 discPoint;
VARYING vec3 worldPoint;
VARYING vec3 worldNormal;
void MAIN()
{
    float r = length(discPoint);
    vec3 n = normalize(worldNormal);
    vec3 v = normalize(CAMERA_POSITION - worldPoint);
    float top = smoothstep(0.50, 0.92, n.y);
    float fresnel = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);

    // Swept window reflection: elongate it across the groove tangent, not along a painted ring.
    vec2 radial = normalize(worldPoint.xz - spindleXZ + vec2(0.0001));
    vec2 tangent = vec2(-radial.y, radial.x);
    vec3 halfRay = normalize(v + normalize(vec3(-0.70, 0.85, -0.50)));
    float stripe = exp(-18.0 * pow(dot(halfRay.xz, tangent), 2.0));
    float window = stripe * mix(0.28, 1.0, smoothstep(-0.55, 0.6, radial.x));
    float gloss = window * (0.65 + 0.35 * fresnel);

    // Hairline lands disappear when undersampled instead of flashing as the disc turns.
    float phase = r * 5.7;
    float sampleWidth = fwidth(phase);
    float hairline = 1.0 - smoothstep(0.028, 0.085 + min(sampleWidth, 0.14), abs(fract(phase) - 0.5));
    float resolved = (1.0 - smoothstep(0.32, 0.85, sampleWidth));
    float lead = 1.0 - smoothstep(0.05, 0.39, abs(r - (discRadius - .15)));
    vec3 body = vec3(0.069, 0.068, 0.071) + vec3(0.018, 0.019, 0.022) * fresnel;
    body += top * (vec3(0.158, 0.155, 0.152) * gloss + vec3(0.017) * hairline * resolved * (0.21 + gloss));
    body += vec3(0.066, 0.057, 0.048) * lead * (0.31 + 0.69 * window);
    FRAGCOLOR = vec4(body, 1.0);
}
