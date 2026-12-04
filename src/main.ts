import shaderSource from './shader.slang?raw'
import { compileSlang } from './slang'

const canvas = document.querySelector<HTMLCanvasElement>('#canvas')!

const fallbackWGSL = `
struct Uniforms {
  resolution: vec2f,
  time: f32,
}

@group(0) @binding(0)
var<uniform> uniforms: Uniforms;

@vertex
fn vertexMain(@builtin(vertex_index) index: u32) -> @builtin(position) vec4f {
  let points = array(
    vec2f(-1.0, -3.0),
    vec2f(3.0, 1.0),
    vec2f(-1.0, 1.0),
  );
  return vec4f(points[index], 0.0, 1.0);
}

@fragment
fn fragmentMain(@builtin(position) frag: vec4f) -> @location(0) vec4f {
  let uv = (frag.xy * 2.0 - uniforms.resolution) / uniforms.resolution.y;
  let t = uniforms.time * 0.18;

  var color = 0.0;
  for (var i = 0u; i < 5u; i++) {
    let fi = f32(i);
    let position = uv * (1.15 + fi * 0.09);
    color += sin(position.x * 2.2 + sin(position.y * 2.0 + t + fi) + t) * 0.12;
  }

  let distanceFromCenter = length(uv);
  let glow = exp(-distanceFromCenter * 1.35);
  let aurora = vec3f(0.12, 0.22, 0.28) + vec3f(0.55, 0.9, 0.55) * color;

  return vec4f(aurora * glow + vec3f(0.025, 0.035, 0.06), 1.0);
}
`

async function start() {
  if (!navigator.gpu) {
    fallback2D()
    return
  }

  let adapter: GPUAdapter | null
  try {
    adapter = await navigator.gpu.requestAdapter()
  } catch (error) {
    console.warn('WebGPU adapter unavailable.', error)
    fallback2D()
    return
  }

  if (!adapter) {
    fallback2D()
    return
  }

  const device = await adapter.requestDevice()
  const context = canvas.getContext('webgpu')
  if (!context) return

  const format = navigator.gpu.getPreferredCanvasFormat()
  context.configure({ device, format, alphaMode: 'opaque' })

  let shaderWGSL = fallbackWGSL

  try {
    const compiled = await compileSlang(shaderSource)
    shaderWGSL = compiled.fragment
  } catch (error) {
    console.warn('Slang compilation failed; using fallback WGSL.', error)
  }

  const module = device.createShaderModule({ code: shaderWGSL })

  const pipeline = device.createRenderPipeline({
    layout: 'auto',
    vertex: { module, entryPoint: 'vertexMain' },
    fragment: { module, entryPoint: 'fragmentMain', targets: [{ format }] },
    primitive: { topology: 'triangle-list' },
  })

  const draw = () => {
    const dpr = Math.min(window.devicePixelRatio, 2)
    const width = Math.max(1, Math.floor(canvas.clientWidth * dpr))
    const height = Math.max(1, Math.floor(canvas.clientHeight * dpr))

    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width
      canvas.height = height
    }

    const encoder = device.createCommandEncoder()
    const pass = encoder.beginRenderPass({
      colorAttachments: [{
        view: context.getCurrentTexture().createView(),
        clearValue: { r: 0.03, g: 0.04, b: 0.07, a: 1 },
        loadOp: 'clear',
        storeOp: 'store',
      }],
    })

    pass.setPipeline(pipeline)
    pass.draw(3)
    pass.end()
    device.queue.submit([encoder.finish()])

    requestAnimationFrame(draw)
  }

  requestAnimationFrame(draw)
}

const fallback2D = () => {
  const context = canvas.getContext('2d')
  if (!context) return

  const draw = (now: number) => {
    const dpr = Math.min(window.devicePixelRatio, 2)
    const width = Math.max(1, Math.floor(canvas.clientWidth * dpr))
    const height = Math.max(1, Math.floor(canvas.clientHeight * dpr))

    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width
      canvas.height = height
    }

    const gradient = context.createRadialGradient(
      width * (0.5 + Math.sin(now * 0.0004) * 0.12),
      height * 0.48,
      0,
      width * 0.5,
      height * 0.5,
      Math.max(width, height) * 0.7,
    )
    gradient.addColorStop(0, '#8abfb4')
    gradient.addColorStop(0.35, '#1a3a43')
    gradient.addColorStop(1, '#080b10')
    context.fillStyle = gradient
    context.fillRect(0, 0, width, height)
    requestAnimationFrame(draw)
  }

  requestAnimationFrame(draw)
}

void start()
