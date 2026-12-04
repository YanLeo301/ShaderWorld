struct VertexOutput
{
    float4 position : SV_Position;
    float2 uv;
}

[shader("vertex")]
VertexOutput vertexMain(uint vertexId : SV_VertexID)
{
    float2 positions[3] =
    {
        float2(-1.0, -3.0),
        float2(3.0, 1.0),
        float2(-1.0, 1.0),
    };

    VertexOutput output;
    output.position = float4(positions[vertexId], 0.0, 1.0);
    output.uv = positions[vertexId];
    return output;
}

[shader("fragment")]
float4 fragmentMain(VertexOutput input) : SV_Target
{
    float2 uv = input.uv;
    float rings = sin(length(uv) * 18.0 - 2.0);

    float3 deep = float3(0.03, 0.05, 0.09);
    float3 glow = float3(0.45, 0.75, 0.72) * (0.12 + 0.88 * max(rings, 0.0));

    return float4(deep + glow * exp(-length(uv) * 0.45), 1.0);
}
