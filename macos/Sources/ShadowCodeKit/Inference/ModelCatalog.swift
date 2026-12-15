import Foundation

/// A model ShadowCode offers to download. Everything shown before the download (size,
/// license, source) comes from this pinned entry, and the file is checked against its
/// SHA-256 before it is used.
public struct CatalogModel: Sendable, Identifiable, Equatable {
    public var id: String
    public var name: String
    public var publisher: String
    public var summary: String
    public var fileName: String
    public var sizeBytes: Int64
    public var sha256: String
    public var license: String
    public var licenseURL: URL
    public var downloadURL: URL
    public var pageURL: URL
    /// Context ShadowCode runs it with. Agents such as Hermes need at least 64K.
    public var contextLength: Int
    /// Bytes of KV cache per token of context at q8_0 (layers x KV heads x head size x 2 x ~1.06).
    /// For sliding-window models only the full-attention layers count; the windowed layers'
    /// fixed cache is small and sits inside the runtime overhead.
    public var kvBytesPerToken: Int64
    /// False for models ShadowCode knows and verifies but doesn't offer to download:
    /// they can only be imported from a file the user already has.
    public var downloadable: Bool = true

    /// Weights + KV cache for the full context + runtime overhead.
    public var estimatedMemoryBytes: Int64 {
        sizeBytes + kvBytesPerToken * Int64(contextLength) + 600 * 1_048_576
    }
}

public enum ModelCatalog {
    /// Measured on an Apple M6 (24 GB): 949 tokens/s prompt, 34 tokens/s generation with
    /// llama.cpp b13331 Metal (see .ai-learning/PERFORMANCE_BASELINE.md).
    public static let qwen3_4b = CatalogModel(
        id: "qwen3-4b-instruct-2507",
        name: "Qwen3 4B Instruct (2507)",
        publisher: "Qwen (Alibaba Cloud)",
        summary: "A small, fast general model with tool calling. Good for trying agents on any Apple silicon Mac.",
        fileName: "Qwen3-4B-Instruct-2507-Q4_K_M.gguf",
        sizeBytes: 2_497_281_120,
        sha256: "3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597",
        license: "Apache License 2.0",
        licenseURL: URL(string: "https://huggingface.co/Qwen/Qwen3-4B-Instruct-2507/blob/main/LICENSE")!,
        downloadURL: URL(string: "https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF/resolve/a06e946bb6b655725eafa393f4a9745d460374c9/Qwen3-4B-Instruct-2507-Q4_K_M.gguf")!,
        pageURL: URL(string: "https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF")!,
        contextLength: 65_536,
        kvBytesPerToken: 36 * 8 * 128 * 2 * 106 / 100
    )

    /// Import-only: chosen by the owner for testing larger local models. Its general.name
    /// metadata differs from the file name, so it is identified by size and SHA-256 only.
    /// Dense 28B, 52 layers, 2 KV heads x 128; 13 full-attention layers, the other 39 use a
    /// 2,048-token sliding window, so 64K of context costs about 0.5 GB of q8_0 KV cache.
    public static let museGlimmer30B = CatalogModel(
        id: "muse-glimmer-30b-heretic-iq3m",
        name: "Muse Glimmer 30B Heretic (IQ3_M)",
        publisher: "0bserverx (community GGUF)",
        summary: "A large dense model for Macs with 24 GB or more. Imported from a file you already have; ShadowCode doesn't download it.",
        fileName: "Muse-Glimmer-30B-Heretic-IQ3_M.gguf",
        sizeBytes: 12_818_272_608,
        sha256: "5ace6dcf002ad8d61e0e258506f45bd2357c307611acfe0671c5b9db1c224c76",
        license: "Apache License 2.0",
        licenseURL: URL(string: "https://huggingface.co/0bserverx/Muse-Glimmer-30B-Heretic-Uncensored-GGUF/blob/eaf39674f48ffd90734bcb795f1b1beb19712e4e/LICENSE")!,
        downloadURL: URL(string: "https://huggingface.co/0bserverx/Muse-Glimmer-30B-Heretic-Uncensored-GGUF/resolve/eaf39674f48ffd90734bcb795f1b1beb19712e4e/Muse-Glimmer-30B-Heretic-IQ3_M.gguf")!,
        pageURL: URL(string: "https://huggingface.co/0bserverx/Muse-Glimmer-30B-Heretic-Uncensored-GGUF")!,
        contextLength: 65_536,
        kvBytesPerToken: 13 * 2 * 128 * 2 * 106 / 100,
        downloadable: false
    )

    public static let all: [CatalogModel] = [qwen3_4b, museGlimmer30B]

    public static func entry(_ id: String) -> CatalogModel? { all.first { $0.id == id } }

    /// The model onboarding recommends: the largest downloadable model that runs well within
    /// this Mac's memory budget, else the smallest downloadable one (shown with its fit).
    public static func recommended(budget: Int64 = MemoryBudget.defaultBudget()) -> CatalogModel? {
        let downloadable = all.filter(\.downloadable)
        return downloadable.filter { MemoryBudget.fit($0, budget: budget) == .fits }.max { $0.sizeBytes < $1.sizeBytes }
            ?? downloadable.min { $0.sizeBytes < $1.sizeBytes }
    }
}

/// Unified memory on this Mac and how much of it local models may use.
public enum MemoryBudget {
    public static var physicalBytes: Int64 { Int64(ProcessInfo.processInfo.physicalMemory) }

    /// Default share of unified memory a local model may take: the rest stays for macOS,
    /// apps and the agents themselves.
    public static func defaultBudget(physical: Int64 = physicalBytes) -> Int64 {
        let gib: Int64 = 1 << 30
        // Keep at least 8 GB free, and never plan for more than 75%.
        return max(0, min(physical * 3 / 4, physical - 8 * gib))
    }

    public enum Fit: Sendable, Equatable {
        case fits
        case tight
        case tooLarge
    }

    public static func fit(_ model: CatalogModel, budget: Int64) -> Fit {
        let need = model.estimatedMemoryBytes
        if need > budget { return .tooLarge }
        if need > budget * 8 / 10 { return .tight }
        return .fits
    }
}
