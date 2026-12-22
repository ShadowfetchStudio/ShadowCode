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
        summary: "A small, fast general model with tool calling. Good for trying agents on a Mac with 16 GB of memory or more.",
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

    static var smallestDownload: CatalogModel? { all.filter(\.downloadable).min { $0.sizeBytes < $1.sizeBytes } }

    /// The model onboarding recommends: the largest downloadable model that runs well within
    /// this Mac's memory budget, else the smallest one that can be loaded at all (a tight fit
    /// is all a 16 GB Mac has), else none.
    public static func recommended(budget: Int64 = MemoryBudget.defaultBudget()) -> CatalogModel? {
        let downloadable = all.filter(\.downloadable)
        return downloadable.filter { MemoryBudget.fit($0, budget: budget) == .fits }.max { $0.sizeBytes < $1.sizeBytes }
            ?? downloadable.filter { MemoryBudget.fit($0, budget: budget) != .tooLarge }.min { $0.sizeBytes < $1.sizeBytes }
    }
}

/// What local models may use on this Mac: its memory and the limits saved in Settings ›
/// Local Models. Screens show these, never the defaults.
public struct ModelLimits: Sendable, Equatable {
    public static let budgetKey = "models.memory_budget_gb"
    public static let idleKey = "models.idle_minutes"

    public var physicalBytes: Int64
    public var budget: Int64
    /// Quiet minutes before the model is unloaded.
    public var idleMinutes: Int

    /// Settings are read the way `Coordinator.applyModelSettings` reads them: a value that
    /// can't be used leaves the default.
    public init(physicalBytes: Int64 = MemoryBudget.physicalBytes, budgetSetting: String? = nil, idleSetting: String? = nil) {
        self.physicalBytes = physicalBytes
        budget = MemoryBudget.defaultBudget(physical: physicalBytes)
        idleMinutes = 15
        if let gb = budgetSetting.flatMap(Double.init), gb >= 0, let bytes = Int64(exactly: (gb * 1_073_741_824).rounded(.towardZero)) {
            budget = bytes
        }
        if let minutes = idleSetting.flatMap(Int.init), minutes > 0, minutes <= Int.max / 60 { idleMinutes = minutes }
    }

    /// Why a model can't be loaded.
    public enum Shortage: Sendable, Equatable {
        /// This Mac doesn't have the memory, whatever the limit.
        case mac
        /// A higher limit in Settings › Local Models would allow it.
        case limit
    }

    public func shortage(for model: CatalogModel) -> Shortage? {
        guard MemoryBudget.fit(model, budget: budget) == .tooLarge else { return nil }
        return model.estimatedMemoryBytes > MemoryBudget.maximumBudget(physical: physicalBytes) ? .mac : .limit
    }

    /// Set when ShadowCode offers no model that can be loaded here.
    public var shortage: Shortage? {
        recommendedModel == nil ? ModelCatalog.smallestDownload.flatMap { shortage(for: $0) } : nil
    }


    public var recommendedModel: CatalogModel? { ModelCatalog.recommended(budget: budget) }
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

    /// The highest limit Settings › Local Models offers.
    public static func maximumBudget(physical: Int64 = physicalBytes) -> Int64 { max(4 << 30, physical - 4 << 30) }

    /// What to do about a model that needs more than the budget.
    static func advice(for model: CatalogModel, physical: Int64 = physicalBytes) -> String {
        let highest = maximumBudget(physical: physical)
        if model.estimatedMemoryBytes <= highest { return "Raise the memory limit in Settings › Local Models." }
        if ModelCatalog.recommended(budget: highest) != nil { return "Choose a smaller model in Models." }
        return "Use an agent with an online service, such as Grok, or a Mac with more memory."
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
