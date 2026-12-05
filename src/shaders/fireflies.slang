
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

float2 hash22(float2 p)
{
    return float2(
        hash21(p),
        hash21(p + 17.17)
    );
}

float2 wander(float2 id, float time, float speed)
{
    float stepTime = floor(time * speed);
    float blend = frac(time * speed);
    blend = blend * blend * (3.0 - 2.0 * blend);

    float2 from = hash22(id + stepTime * 19.19);
    float2 to = hash22(id + (stepTime + 1.0) * 19.19);
    return lerp(from, to, blend) * 2.0 - 1.0;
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

    float gridSize = 16.0;
    float2 gridPos = p * gridSize + params.time * float2(0.8, 0.24);

    float2 cell = floor(gridPos);
    float2 localPos = frac(gridPos);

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
    float auroraY = 0.72 + auroraWave * 0.055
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
    float starMask = step(0.997, hash21(starCell + 24.3));
    float stars = exp(-dot(starOffset, starOffset) / 0.0025) * starMask
                * (1.0 - cloudMask * 0.65);
    color += float3(0.22, 0.3, 0.52) * stars * 0.16;

    for (int y = -1; y <= 1; y++)
    {
        for (int x = -1; x <= 1; x++)
        {
            float2 offset = float2(x, y);
            float2 id = cell + offset;

            float random = hash21(id);
            float2 randomPos = hash22(id + 7.31);
            float depth = hash21(id + 23.7);
            float2 swarmId = floor(id / 3.0);
            float swarmChance = hash21(swarmId + float2(13.1, 7.7));

            if (swarmChance > 0.58 || random > 0.5)
                continue;

            float phase = random * 6.28318;
            float2 swarmDrift = wander(swarmId, params.time, 0.12) * 0.22;
            float individualSpeed = lerp(0.14, 0.38, hash21(id + 17.9));
            float individualRange = lerp(0.14, 0.28, hash21(id + 61.2));
            float2 individualDrift =
                wander(id + 31.7, params.time, individualSpeed) * individualRange
                + wander(id + 73.1, params.time, 0.65 + random * 0.5) * 0.04;
            float hoverSpeed = 0.65 + random * 0.55;
            float2 flutter = float2(
                sin(params.time * hoverSpeed + phase)
                    + 0.4 * sin(params.time * hoverSpeed * 1.7 + phase * 2.7),
                cos(params.time * hoverSpeed * 0.83 + phase * 1.4)
                    + 0.3 * sin(params.time * hoverSpeed * 1.3 + phase * 3.1)
            ) * (0.025 + random * 0.025);

            float2 particlePos =
                0.5 + (randomPos - 0.5) * 0.72
                + swarmDrift + individualDrift + flutter;

            float2 delta = offset + particlePos - localPos;
            float d = length(delta);

            float pulse = 0.5 + 0.5 * sin(
                params.time * (1.1 + random * 1.8) + phase
                + 0.35 * sin(params.time * 0.7 + phase * 3.0)
            );
            float twinkle = 0.22 + 0.78 * pulse * pulse;
            float radius = lerp(0.08, 0.14, depth);
            float glow = exp(-d * d / (radius * radius));
            float wideGlow = exp(-d * d / (radius * radius * 3.0));
            float core = exp(-d * d / (0.035 * 0.035));

            float3 fireflyColor = lerp(
                float3(0.28, 0.82, 0.12),
                float3(0.78, 1.0, 0.36),
                hash21(id + 41.2)
            );
            float brightness = lerp(0.45, 1.0, depth) * twinkle;

            color += fireflyColor * wideGlow * brightness * 0.025;
            color += fireflyColor * glow * brightness * 0.09;
            color += fireflyColor * core * brightness * 2.4;
        }
    }

    color = 1.0 - exp(-color * 1.35);

    return float4(color, 1.0);
}
