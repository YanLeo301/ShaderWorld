export type SlangModule = {
  createGlobalSession(): {
    getCompileTargets?: () => { name: string; value: number }[]
    createSession(target: number): {
      loadModuleFromSource(source: string, moduleName: string, path: string): SlangModuleComponent | null
      createCompositeComponentType(components: unknown[]): {
        link(): SlangComponent
      }
      delete(): void
    } | null
  } | null
  getCompileTargets(): { name: string; value: number }[]
  getLastError(): { type: string; message: string }
}

export type SlangModuleComponent = {
  findAndCheckEntryPoint(name: string, stage: number): SlangEntryPoint | null
}

export type SlangEntryPoint = object

export type SlangComponent = {
  getEntryPointCode(entryPointIndex: number, targetIndex: number): string
  getTargetCode(targetIndex: number): string
}

const loadWasmModule = async (): Promise<SlangModule> => {
  const baseUrl = import.meta.env.BASE_URL
  const compilerUrl = new URL(`${baseUrl}slang/slang-wasm.js`, window.location.origin).href
  // The Emscripten module is an ES module with a default async factory.
  const compilerModule = await import(/* @vite-ignore */ compilerUrl)
  return compilerModule.default({ locateFile: () => `${baseUrl}slang/slang-wasm.wasm` })
}

export async function compileSlang(
  source: string,
  vertexEntryPoint = 'vertexMain',
  fragmentEntryPoint = 'fragmentMain',
): Promise<{ vertex: string; fragment: string }> {
  const slang = await loadWasmModule()
  const globalSession = slang.createGlobalSession()
  if (!globalSession) {
    const error = slang.getLastError()
    throw new Error(`${error.type}: ${error.message}`)
  }

  const targets = slang.getCompileTargets()
  const wgslTarget = targets.find((target) => target.name === 'WGSL')
  if (!wgslTarget) throw new Error('This Slang build does not provide a WGSL target.')

  const session = globalSession.createSession(wgslTarget.value)
  if (!session) {
    const error = slang.getLastError()
    throw new Error(`${error.type}: ${error.message}`)
  }

  try {
    const module = session.loadModuleFromSource(source, 'user', '/user.slang')
    if (!module) {
      const error = slang.getLastError()
      throw new Error(`${error.type}: ${error.message}`)
    }

    const vertex = module.findAndCheckEntryPoint(vertexEntryPoint, 1)
    const fragment = module.findAndCheckEntryPoint(fragmentEntryPoint, 5)
    if (!vertex) throw new Error(`Could not find Slang vertex entry point '${vertexEntryPoint}'.`)
    if (!fragment) throw new Error(`Could not find Slang fragment entry point '${fragmentEntryPoint}'.`)

    const composite = session.createCompositeComponentType([module, vertex, fragment])
    const linked = composite.link()
    const wgsl = linked.getTargetCode(0)

    return {
      vertex: wgsl,
      fragment: wgsl,
    }
  } finally {
    session.delete()
  }
}
