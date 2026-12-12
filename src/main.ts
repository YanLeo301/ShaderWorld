import shaderSource from './shaders/fireflies.slang?raw'
import { compileSlang } from './slang'

const canvas = document.querySelector<HTMLCanvasElement>('#canvas')!

async function start() {
  if (!navigator.gpu) {
    throw new Error('WebGPU is not supported by this browser.')
  }

  const adapter = await navigator.gpu.requestAdapter()
  if (!adapter) {
    throw new Error('No suitable WebGPU adapter was found.')
  }

  const device = await adapter.requestDevice()
  const context = canvas.getContext('webgpu')
  if (!context) {
    throw new Error('Could not create a WebGPU canvas context.')
  }

  const format = navigator.gpu.getPreferredCanvasFormat()
  context.configure({ device, format, alphaMode: 'opaque' })

  const compiled = await compileSlang(shaderSource)
  const module = device.createShaderModule({ code: compiled.fragment })
  const uniformBuffer = device.createBuffer({
    size: 16,
    usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST,
  })

  const pipeline = device.createRenderPipeline({
    layout: 'auto',
    vertex: { module, entryPoint: 'vertexMain' },
    fragment: { module, entryPoint: 'fragmentMain', targets: [{ format }] },
    primitive: { topology: 'triangle-list' },
  })

  const bindGroup = device.createBindGroup({
    layout: pipeline.getBindGroupLayout(0),
    entries: [{ binding: 0, resource: { buffer: uniformBuffer } }],
  })
  const uniformData = new Float32Array(4)
  const startedAt = performance.now()

  const draw = () => {
    const dpr = Math.min(window.devicePixelRatio, 1.5)
    const width = Math.max(1, Math.floor(canvas.clientWidth * dpr))
    const height = Math.max(1, Math.floor(canvas.clientHeight * dpr))

    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width
      canvas.height = height
    }

    uniformData[0] = width
    uniformData[1] = height
    uniformData[2] = (performance.now() - startedAt) * 0.001
    device.queue.writeBuffer(uniformBuffer, 0, uniformData)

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
    pass.setBindGroup(0, bindGroup)
    pass.draw(3)
    pass.end()
    device.queue.submit([encoder.finish()])

    requestAnimationFrame(draw)
  }

  requestAnimationFrame(draw)
}

void start()
