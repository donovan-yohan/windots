VARYING vec3 armPoint;
VARYING vec3 worldPoint;
VARYING vec3 worldNormal;

void MAIN()
{
    armPoint = VERTEX;
    worldPoint = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    worldNormal = normalize(NORMAL_MATRIX * NORMAL);
    POSITION = MODELVIEWPROJECTION_MATRIX * vec4(VERTEX, 1.0);
}
