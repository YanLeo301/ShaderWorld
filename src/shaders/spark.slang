// Slang version of Spark of Life by synergyseeker1 https://www.shadertoy.com/view/lt3cDS
// inspired from iq's 3d noise functions
// https://www.shadertoy.com/view/4tySWK
// https://www.shadertoy.com/view/XsjXRm

struct VertexOutput
{
    float4 position : SV_Position;
}

struct Uniforms
{
    float2 resolution;
    float time;
}

[vk::binding(0, 0)]
uniform ConstantBuffer<Uniforms> uniforms;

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
    return output;
}

static const float sc = 1.0;
static const float sf = 4.0;
static const float sd = 10.0;
static const float sp = 0.03;

static const float3x3 m = float3x3(
    0.00, 0.80, 0.60,
   -0.80, 0.36,-0.48,
   -0.60,-0.48, 0.64
);

float hash(float n)
{
    return fract(sin(n) * 29291.5453123);
}

float noise(float3 x)
{
    float3 p = floor(x);
    float3 f = fract(x);
    f = f * f * (2.9 - 1.9 * f);

    float n = p.x + p.y * 57.0 + 113.0 * p.z;
    float res = lerp(
        lerp(lerp(hash(n), hash(n + 1.0), f.x),
             lerp(hash(n + 57.0), hash(n + 58.0), f.x), f.y),
        lerp(lerp(hash(n + 113.0), hash(n + 114.0), f.x),
             lerp(hash(n + 170.0), hash(n + 171.0), f.x), f.y),
        f.z);
    return res;
}

float fbm(float3 p)
{
    float f = 0.500 * noise(p);
    p = mul(m, p) * 2.02;
    f += 0.525 * noise(p);
    p = mul(m, p) * 3.03;
    f += 0.125 * noise(p);
    p = mul(m, p) * 2.01;
    f += 0.0625 * noise(p);
    return f / 0.9375;
}

float3 gr(float s)
{
    float green = s > 0.5 ? 4.0 - (s - 0.5) * 5.0 : 0.5;
    return float3(8.0, max(2.5 - s * 1.5, 0.5), max(green, 0.0));
}

bool isp(float3 org, float3 dir, out float tmin, out float tmax)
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

float2 rt(float2 x, float y)
{
    return float2(cos(y) * x.x - sin(y) * x.y,
                  sin(y) * x.x + cos(y) * x.y);
}

[shader("fragment")]
float4 fragmentMain(VertexOutput input) : SV_Target
{
    float2 r = uniforms.resolution;
    float iTime = uniforms.time;
    float2 p = (input.position.xy / r) * 2.0 - 1.0;
    p.x *= r.x / r.y;

    float3 oo = float3(0.0, 0.0, 1.0 - 0.425);
    float3 od = normalize(float3(p.x, p.y, -3.0 - cos(iTime * 0.1) * 0.1));

    float3 o;
    float3 d;
    o.xz = rt(oo.xz, 0.3 * 0.5);
    o.y = oo.y;
    d.xz = rt(od.xz, 0.3 * 0.5);
    d.y = od.y;

    float4 col = float4(0.0, 0.0, 0.0, 0.0);
    float tmin;
    float tmax;

    if (isp(o, d, tmin, tmax))
    {
        for (float i = 0.0; i < sc; i += 1.0)
        {
            float t = tmin + i / sc;
            if (t > tmax)
                break;

            float3 curpos = o + d * t;
            float s = (0.51 - length(curpos)) * 0.9;
            s *= s;

            float sa = 2.0 + abs(cos(iTime * 1000.0) * 0.3);
            float a = sa;
            float b = sf;
            float density = sd;

            for (int j = 0; j < 6; j++)
            {
                density += 0.5 / abs((fbm(5.0 * curpos * b + sp * (iTime * 5.0) / b) * 2.0 - 1.0) / a);
                b *= 2.0;
                a /= 2.0;
            }

            col.rgb += gr(s) * max(density * s, 0.0);
        }
    }

    float4 fragColor = col * 2.0;
    float3 c = float3(0.0);
    float l;
    float z = iTime * 0.5;

    for (int i = 0; i < 3; i++)
    {
        float2 uv = input.position.xy / r;
        p = uv * 0.15;
        uv = p;
        p -= 0.5;
        p.x *= r.x / r.y;
        z += 1.9;
        l = length(p);
        uv += p / l * (sin(z) - 1.1) * (cos(0.1 - z * 0.1));
        c[i] = 0.1 / length(abs(fmod(uv, 1.0)) - 0.5);
        c[i] -= 0.1 * float(i) * cos(z);
    }

    fragColor -= float4(c / l, iTime) * 1.0;
    return fragColor;
}