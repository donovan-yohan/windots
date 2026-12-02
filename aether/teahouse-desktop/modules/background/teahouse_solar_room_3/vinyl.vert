// Centre-relative positions are in Qt scene centimetres.
VARYING vec2 discPoint;
VARYING vec3 worldPoint;
VARYING vec3 worldNormal;
void MAIN()
{
    discPoint = VERTEX.xz;
    worldPoint = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    worldNormal = normalize(NORMAL_MATRIX * NORMAL);
    POSITION = MODELVIEWPROJECTION_MATRIX * vec4(VERTEX, 1.0);
}
