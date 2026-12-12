
struct ShaderParams
{
    float2 resolution;
    float time;
};

ConstantBuffer<ShaderParams> params;

float hash21(float2 p)
{
    p = frac(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return frac(p.x * p.y);
}

float noise21(float2 p)
{
    float2 cell = floor(p);
    float2 f = frac(p);
    f = f * f * (3.0 - 2.0 * f);

    float a = hash21(cell);
    float b = hash21(cell + float2(1.0, 0.0));
    float c = hash21(cell + float2(0.0, 1.0));
    float d = hash21(cell + float2(1.0, 1.0));
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float fieldHorizon(float x)
{
    return 0.68 + 0.01 * sin(x * 8.0)
         + 0.005 * sin(x * 19.0 + 1.3);
}

float2 hash22(float2 p)
{
    return float2(
        hash21(p),
        hash21(p + 17.17)
    );
}

static const float3x3 sparkMatrix = float3x3(
    0.00, 0.80, 0.60,
   -0.80, 0.36,-0.48,
   -0.60,-0.48, 0.64
);

float sparkHash(float n)
{
    return frac(sin(n) * 29291.5453123);
}

float sparkNoise(float3 x)
{
    float3 p = floor(x);
    float3 f = frac(x);
    f = f * f * (2.9 - 1.9 * f);

    float n = p.x + p.y * 57.0 + 113.0 * p.z;
    float res = lerp(
        lerp(lerp(sparkHash(n), sparkHash(n + 1.0), f.x),
             lerp(sparkHash(n + 57.0), sparkHash(n + 58.0), f.x), f.y),
        lerp(lerp(sparkHash(n + 113.0), sparkHash(n + 114.0), f.x),
             lerp(sparkHash(n + 170.0), sparkHash(n + 171.0), f.x), f.y),
        f.z);
    return res;
}

float sparkFbm(float3 p)
{
    float f = 0.500 * sparkNoise(p);
    p = mul(sparkMatrix, p) * 2.02;
    f += 0.525 * sparkNoise(p);
    p = mul(sparkMatrix, p) * 3.03;
    f += 0.125 * sparkNoise(p);
    p = mul(sparkMatrix, p) * 2.01;
    f += 0.0625 * sparkNoise(p);
    return f / 0.9375;
}

bool sparkIntersect(float3 org, float3 dir, out float tmin, out float tmax)
{
    bool hit = false;
    float a = dot(dir, dir);
    float b = 2.0 * dot(org, dir);
    float c = dot(org, org) - 0.7 * 0.5;
    float disc = b * b - 4.0 * a * c;
    tmin = tmax = 1.0;

    if (disc > 0.0)
    {
        float sdisc = sqrt(disc);
        float t0 = (-b - sdisc) / (0.1 * a);
        float t1 = (-b + sdisc) / (2.2 * a);

        tmax = t1;
        if (t0 >= 0.0)
            tmin = t0;
        hit = true;
    }
    return hit;
}

float2 sparkRotate(float2 p, float angle)
{
    return float2(cos(angle) * p.x - sin(angle) * p.y,
                  sin(angle) * p.x + cos(angle) * p.y);
}

[shader("vertex")]
float4 vertexMain(uint id : SV_VertexID) : SV_Position
{
    if (id == 0) return float4(-1.0, -1.0, 0.0, 1.0);
    if (id == 1) return float4( 3.0, -1.0, 0.0, 1.0);

    return float4(-1.0, 3.0, 0.0, 1.0);
}

[shader("fragment")]
float4 fragmentMain(
    float4 fragCoord : SV_Position
) : SV_Target
{
    float2 p = (fragCoord.xy - 0.5 * params.resolution)
             / params.resolution.y;

    float vignette = 1.0 - smoothstep(0.3, 1.25, length(p));
    float2 skyUV = fragCoord.xy / params.resolution;
    float3 color = float3(0.0015, 0.003, 0.012)
                 + float3(0.003, 0.012, 0.025) * skyUV.y
                 + float3(0.002, 0.006, 0.008) * vignette;

    float2 cloudUV = float2(
        skyUV.x * 3.2 + params.time * 0.008,
        skyUV.y * 8.0 + skyUV.x * 1.2 + params.time * 0.002
    );
    float cloudBase = noise21(cloudUV);
    float cloudDetail = noise21(cloudUV * 2.3 + float2(5.2, 1.7));
    float cloudNoise = cloudBase * 0.72 + cloudDetail * 0.28;
    float cloudHeight = (skyUV.y - 0.62) / 0.42;
    float cloudLayer = exp(-cloudHeight * cloudHeight);
    float cloudMask = smoothstep(0.34, 0.64, cloudNoise) * cloudLayer;
    color = lerp(color, float3(0.007, 0.012, 0.028), cloudMask * 0.62);
    float auroraVisibility = 1.0 - cloudMask * 0.28;

    float auroraDrift = params.time * 0.006;
    float skyNoise = noise21(float2(
        (skyUV.x + auroraDrift) * 2.4 + params.time * 0.025,
        skyUV.y * 1.6
    ));
    float auroraWave = sin((skyUV.x + auroraDrift) * 5.2 + skyNoise * 5.0 + params.time * 0.08)
                     + 0.25 * sin((skyUV.x + auroraDrift) * 12.0 - params.time * 0.05)
                     + (skyNoise - 0.5) * 0.35;
    float auroraY = 0.42 + auroraWave * 0.055
                  + sin(params.time * 0.035) * 0.012;
    float curtainNoise = noise21(float2(
        (skyUV.x + auroraDrift) * 12.0 + skyUV.y * 1.5 + params.time * 0.025,
        skyUV.y * 2.8 - params.time * 0.015
    ));
    float curtains = smoothstep(0.15, 0.85, curtainNoise);
    float bandOffset = skyUV.y - auroraY;
    float veilOffset = skyUV.y - (auroraY - 0.08);
    float violetOffset = skyUV.y - (auroraY + 0.035);
    float auroraBand = exp(-(bandOffset * bandOffset) / 0.018)
                     * (0.72 + 0.28 * curtainNoise);
    float auroraVeil = exp(-(veilOffset * veilOffset) / 0.055) * curtains;
    float violetEdge = exp(-(violetOffset * violetOffset) / 0.003);

    color += float3(0.012, 0.12, 0.056) * auroraBand * auroraVisibility;
    color += float3(0.008, 0.045, 0.12) * auroraVeil * 0.32 * auroraVisibility;
    color += float3(0.035, 0.018, 0.12) * violetEdge * auroraBand * 0.1 * auroraVisibility;
    float cloudAuroraGlow = cloudMask * (auroraBand * 0.3 + auroraVeil * 0.7);
    color += float3(0.004, 0.065, 0.012) * cloudAuroraGlow;

    float2 starGrid = fragCoord.xy / 7.0;
    float2 starCell = floor(starGrid);
    float2 starOffset = frac(starGrid) - hash22(starCell + 81.7);
    float starMask = step(0.995, hash21(starCell + 24.3));
    float stars = exp(-dot(starOffset, starOffset) / 0.0025) * starMask
                * (1.0 - cloudMask * 0.65);
    color += float3(0.22, 0.3, 0.52) * stars * 0.2;

    float aspect = params.resolution.x / params.resolution.y;
    float2 moonScreen = skyUV * 2.0 - 1.0;
    moonScreen.x *= aspect;
    moonScreen *= 1.85;
    float moonScreenDistance = length(moonScreen);
    float moonHalo = exp(-pow((moonScreenDistance - 0.8) / 0.75, 2.0))
                   * (1.0 - smoothstep(1.3, 2.6, moonScreenDistance));
    color += float3(0.015, 0.04, 0.09) * moonHalo;

    float3 moonOrigin = float3(0.0, 0.0, 1.0 - 0.425);
    float3 moonDirection = normalize(float3(
        moonScreen.x,
        moonScreen.y,
        -3.0 - cos(params.time * 0.1) * 0.1
    ));
    float3 moonRayOrigin;
    float3 moonRayDirection;
    moonRayOrigin.xz = sparkRotate(moonOrigin.xz, 0.15);
    moonRayOrigin.y = moonOrigin.y;
    moonRayDirection.xz = sparkRotate(moonDirection.xz, 0.15);
    moonRayDirection.y = moonDirection.y;

    float3 moonColor = float3(0.0);
    float moonTmin;
    float moonTmax;
    if (sparkIntersect(moonRayOrigin, moonRayDirection, moonTmin, moonTmax))
    {
        float t = moonTmin;
        if (t <= moonTmax)
        {
            float3 currentPosition = moonRayOrigin + moonRayDirection * t;
            float densityShape = (0.51 - length(currentPosition)) * 0.9;
            densityShape *= densityShape;

            float densityScale = 2.0 + abs(cos(params.time * 1000.0) * 0.3);
            float frequency = 4.0;
            float density = 10.0;
            for (int octave = 0; octave < 6; octave++)
            {
                density += 0.5 / abs(
                    (sparkFbm(5.0 * currentPosition * frequency
                    + 0.03 * (params.time * 5.0) / frequency) * 2.0 - 1.0)
                    / densityScale
                );
                frequency *= 2.0;
                densityScale *= 0.5;
            }

            moonColor = float3(0.78, 0.9, 1.0)
                      * max(density * densityShape, 0.0) * 2.0;
        }
    }
    color += moonColor;

    float grassX = skyUV.x * aspect;
    float horizonY = fieldHorizon(skyUV.x);
    float hazeNoise = noise21(float2(skyUV.x * 6.0, params.time * 0.02));
    float skyHaze = 1.0 - smoothstep(0.0, 0.18, horizonY - skyUV.y);
    float hazeAmount = skyHaze * (0.2 + 0.1 * hazeNoise);
    color = lerp(color, float3(0.025, 0.065, 0.08), hazeAmount);

    if (skyUV.y > horizonY - 0.025)
    {
        float groundMask = smoothstep(horizonY - 0.008, horizonY + 0.006, skyUV.y);
        float groundDepth = saturate((skyUV.y - horizonY) / (1.0 - horizonY));
        float moonFieldDistance = (grassX - aspect * 0.5) * 0.9;
        float moonFieldLight = exp(
            -moonFieldDistance * moonFieldDistance / 0.32
        ) * (0.55 + 0.45 * (1.0 - groundDepth));
        float fieldNoise = noise21(float2(skyUV.x * 24.0, skyUV.y * 28.0));
        float3 groundColor = lerp(
            float3(0.014, 0.055, 0.008),
            float3(0.004, 0.02, 0.004),
            groundDepth
        );
        groundColor *= 0.72 + fieldNoise * 0.56;
        groundColor += float3(0.012, 0.025, 0.05) * moonFieldLight;
        color = lerp(color, groundColor, groundMask);

        float grassRowCount = 32.0;
        float grassRow = floor(sqrt(groundDepth) * grassRowCount);
        float2 grassPoint = float2(grassX, skyUV.y);
        for (int row = -1; row <= 1; row++)
        {
            float rowIndex = grassRow + row;
            if (rowIndex < 0.0 || rowIndex >= grassRowCount)
                continue;

            float rowSeed = hash21(float2(rowIndex, 123.4));
            float rowPosition = saturate((rowIndex + rowSeed * 0.55) / (grassRowCount - 1.0));
            float rowDepth = rowPosition * rowPosition;
            float columnCount = lerp(220.0, 130.0, rowPosition);
            float columnCell = floor(grassX * columnCount / aspect);
            for (int blade = -2; blade <= 2; blade++)
            {
                float columnIndex = columnCell + blade;
                float bladeSeed = hash21(float2(columnIndex, rowIndex + 39.7));
                float bladeBaseX = (columnIndex + bladeSeed) * aspect / columnCount;
                float bladeHorizon = fieldHorizon(bladeBaseX / aspect);
                float rowSpacing = 2.0 * rowPosition / (grassRowCount - 1.0);
                float bladeDepth = saturate(rowDepth + (bladeSeed - 0.5) * rowSpacing);
                float bladeGroundY = bladeHorizon + bladeDepth * (1.0 - bladeHorizon);
                float bladeVariation = hash21(float2(columnIndex, rowIndex + 71.2));
                float bladeHue = hash21(float2(columnIndex, rowIndex + 83.3));
                float bladeHeight = lerp(0.008, 0.22, rowPosition)
                                  * lerp(0.45, 1.6, bladeVariation);
                float windPhase = params.time * lerp(0.65, 1.0, bladeVariation)
                                - bladeBaseX * 2.8 + rowDepth * 4.5
                                + bladeSeed * 6.28318;
                float windWave = sin(windPhase)
                               + 0.65 * sin(params.time * 1.35 - bladeBaseX * 5.0
                                          + rowDepth * 3.5 + bladeVariation * 6.28318);
                float gustPhase = params.time * 0.22 - bladeBaseX * 1.4 + rowDepth * 1.6;
                float gust = 0.25 + 0.75 * (0.5 + 0.5 * sin(gustPhase));
                float bladeFlex = lerp(0.8, 1.25, bladeVariation);
                float sway = windWave * gust * bladeFlex * lerp(0.001, 0.038, rowPosition);
                float lean = (bladeSeed - 0.5) * lerp(0.001, 0.03, rowPosition);
                float curve = (hash21(float2(columnIndex, rowIndex + 97.1)) - 0.5)
                            * lerp(0.001, 0.005, rowPosition)
                            + windWave * bladeFlex * lerp(0.0005, 0.006, rowPosition);
                float bladeAlongRaw = (bladeGroundY - skyUV.y) / bladeHeight;
                float bladeAlong = saturate(bladeAlongRaw);
                float segmentCount = 4.0;
                float segmentPosition = bladeAlong * segmentCount;
                float segmentIndex = min(floor(segmentPosition), segmentCount - 1.0);
                float segmentBlend = segmentPosition - segmentIndex;
                float jointStart = segmentIndex / segmentCount;
                float jointEnd = jointStart + 1.0 / segmentCount;
                float jointFlex = lerp(0.0004, 0.012, rowPosition);
                float bendStart = sway * jointStart * jointStart
                                + curve * sin(jointStart * 3.14159)
                                + sin(windPhase + segmentIndex * 1.7) * jointFlex * jointStart;
                float bendEnd = sway * jointEnd * jointEnd
                              + curve * sin(jointEnd * 3.14159)
                              + sin(windPhase + (segmentIndex + 1.0) * 1.7) * jointFlex * jointEnd;
                float bladeCenterX = bladeBaseX + lean * bladeAlong
                                   + lerp(bendStart, bendEnd, segmentBlend);
                float bladeWidth = lerp(0.0004, 0.0024, rowPosition)
                                 * (0.25 + 0.75 * sin(bladeAlong * 3.14159))
                                 * (1.0 - 0.9 * bladeAlong)
                                 * lerp(0.75, 1.25, bladeVariation);
                float horizontalDistance = grassPoint.x - bladeCenterX;
                float bladeAA = 0.5 / params.resolution.y;
                float bladeMask = 1.0 - smoothstep(
                    bladeWidth - bladeAA,
                    bladeWidth + bladeAA,
                    abs(horizontalDistance)
                );
                bladeMask *=
                    smoothstep(-0.05, 0.0, bladeAlongRaw)
                    * (1.0 - smoothstep(0.94, 1.0, bladeAlongRaw));
                float3 bladeColor = lerp(
                    float3(0.013, 0.025, 0.006),
                    lerp(
                        float3(0.095, 0.15, 0.026),
                        float3(0.15, 0.135, 0.035),
                        bladeHue
                    ),
                    bladeVariation
                );
                float tipHighlight = smoothstep(0.65, 1.0, bladeAlong)
                                   * (0.08 + 0.16 * bladeHue);
                bladeColor = lerp(bladeColor, float3(0.15, 0.17, 0.065), tipHighlight);
                bladeColor += float3(0.035, 0.055, 0.1) * moonFieldLight;
                float leafShade = 1.0 - 0.22 * saturate(abs(horizontalDistance) / bladeWidth);
                color += bladeColor * bladeMask * leafShade;
            }
        }

        float distanceFog = 0.35 * (1.0 - smoothstep(0.0, 0.38, groundDepth)) * groundMask;
        color = lerp(color, float3(0.022, 0.055, 0.07), distanceFog);
    }

    float fireflyColumnCount = 22.0;
    float fireflyColumn = floor(skyUV.x * fireflyColumnCount);
    float groundLightMask = smoothstep(
        horizonY - 0.008,
        horizonY + 0.006,
        skyUV.y
    );
    if (skyUV.y > horizonY - 0.28)
    {
        for (int x = -1; x <= 1; x++)
        {
            float column = fireflyColumn + x;
            for (int index = 0; index < 3; index++)
            {
                float2 id = float2(column, index);
                float seed = hash21(id + 7.31);
                float depth = hash21(id + 23.7);
                float anchorX = (column + hash21(id + 11.4)) / fireflyColumnCount;
                float anchorHorizon = fieldHorizon(anchorX);
                float anchorY = anchorHorizon + depth * (1.0 - anchorHorizon);

                float phase = hash21(id + 41.2);
                float flightPhase = frac(params.time * lerp(0.1, 0.19, seed) + phase);
                float skyAltitude = lerp(0.045, 0.28, hash21(id + 61.7));
                float skyY = anchorHorizon - skyAltitude;
                float flightArc = smoothstep(0.0, 1.0, flightPhase);
                float windPhase = params.time * 0.38 - anchorX * 2.7 + depth * 2.0;
                float windStrength = lerp(0.002, 0.02, depth)
                                   * (0.4 + 0.6 * flightArc);
                float drift = sin(windPhase) * windStrength
                            + 0.25 * sin(params.time * 0.7 + phase * 6.28318)
                            * windStrength;
                float driftWithRise = drift
                                    + (hash21(id + 91.4) - 0.5) * 0.02 * flightArc;
                float bob = sin(params.time * 1.1 + phase * 9.0)
                          * lerp(0.0005, 0.005, depth);
                float fireflyY = lerp(anchorY, skyY, flightArc) + bob;
                float2 fireflyPos = float2(anchorX + driftWithRise, fireflyY);
                float2 delta = float2(
                    (skyUV.x - fireflyPos.x) * aspect,
                    skyUV.y - fireflyPos.y
                );
                float distanceSquared = dot(delta, delta);
                float radius = lerp(0.0018, 0.0055, depth);
                float nearGround = smoothstep(
                    horizonY - 0.07,
                    horizonY + 0.04,
                    fireflyPos.y
                );
                float groundLightRadius = radius * lerp(5.0, 8.0, depth);
                float grassIllumination = exp(
                    -distanceSquared / (groundLightRadius * groundLightRadius)
                ) * groundLightMask * nearGround;
                float trailLength = flightArc * lerp(0.015, 0.05, depth);
                float trailWidth = radius * 0.38;
                float2 trailDelta = float2(
                    delta.x + drift * 0.15 * aspect,
                    delta.y - trailLength * 0.5
                );
                float trailGlow = exp(
                    -trailDelta.x * trailDelta.x / (trailWidth * trailWidth + 0.000001)
                    -trailDelta.y * trailDelta.y / (trailLength * trailLength * 0.45 + 0.000001)
                );
                float glow = exp(-distanceSquared / (radius * radius));
                float wideGlow = exp(-distanceSquared / (radius * radius * 5.0));
                float core = exp(-distanceSquared / (radius * radius * 0.16));
                float flightVisibility = smoothstep(0.0, 0.12, flightPhase)
                                       * (1.0 - smoothstep(0.9, 1.0, flightPhase));
                float twinkle = 0.65 + 0.35 * sin(params.time * 2.0 + phase * 6.28318);

                float3 fireflyColor = lerp(
                    float3(0.28, 0.82, 0.12),
                    float3(0.78, 1.0, 0.36),
                    hash21(id + 51.2)
                );
                float brightness = lerp(0.35, 1.0, depth) * twinkle * flightVisibility;

                float3 reflectedFireflyColor = lerp(
                    fireflyColor,
                    float3(0.72, 0.68, 0.32),
                    0.35
                );
                color += reflectedFireflyColor * grassIllumination * brightness * 0.12;
                color += fireflyColor * trailGlow * brightness * 0.12;
                color += fireflyColor * wideGlow * brightness * 0.025;
                color += fireflyColor * glow * brightness * 0.09;
                color += fireflyColor * core * brightness * 2.4;
            }
        }
    }

    float edgeShade = smoothstep(0.35, 1.5, length(p));
    color *= 1.0 - 0.12 * edgeShade;
    color = 1.0 - exp(-color * 1.35);

    return float4(color, 1.0);
}
