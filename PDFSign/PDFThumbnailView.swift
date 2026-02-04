//
//  PDFThumbnailView.swift
//  PDFSign
//
//  PDF 썸네일 생성 및 표시
//

import SwiftUI
import PDFKit

struct PDFThumbnailView: View {
    let url: URL
    let size: CGSize
    
    @State private var thumbnail: UIImage?
    
    var body: some View {
        Group {
            if let thumbnail = thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color(.systemGray5))
                    .frame(width: size.width, height: size.height)
                    .overlay(
                        ProgressView()
                            .scaleEffect(0.7)
                    )
            }
        }
        .task {
            await loadThumbnail()
        }
    }
    
    private func loadThumbnail() async {
        let loadedThumbnail = await Task.detached(priority: .userInitiated) {
            guard url.startAccessingSecurityScopedResource() else { return nil as UIImage? }
            defer { url.stopAccessingSecurityScopedResource() }
            
            guard let document = PDFDocument(url: url),
                  let page = document.page(at: 0) else { return nil as UIImage? }
            
            let thumbnailSize = CGSize(
                width: size.width * UIScreen.main.scale,
                height: size.height * UIScreen.main.scale
            )
            
            return page.thumbnail(of: thumbnailSize, for: .mediaBox)
        }.value
        
        await MainActor.run {
            self.thumbnail = loadedThumbnail
        }
    }
}

// MARK: - Cached Thumbnail View
struct CachedPDFThumbnailView: View {
    let url: URL
    let size: CGSize
    
    @State private var thumbnail: UIImage?
    
    private static var cache = NSCache<NSURL, UIImage>()
    
    var body: some View {
        Group {
            if let thumbnail = thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color(.systemGray5))
                    .frame(width: size.width, height: size.height)
                    .overlay(
                        Image(systemName: "doc.fill")
                            .foregroundStyle(.tertiary)
                    )
            }
        }
        .task {
            await loadThumbnail()
        }
    }
    
    private func loadThumbnail() async {
        // 캐시 확인
        if let cached = Self.cache.object(forKey: url as NSURL) {
            await MainActor.run {
                self.thumbnail = cached
            }
            return
        }
        
        // 썸네일 생성
        let loadedThumbnail = await Task.detached(priority: .background) {
            guard url.startAccessingSecurityScopedResource() else { return nil as UIImage? }
            defer { url.stopAccessingSecurityScopedResource() }
            
            guard let document = PDFDocument(url: url),
                  let page = document.page(at: 0) else { return nil as UIImage? }
            
            let thumbnailSize = CGSize(
                width: size.width * 2,
                height: size.height * 2
            )
            
            return page.thumbnail(of: thumbnailSize, for: .mediaBox)
        }.value
        
        if let thumbnail = loadedThumbnail {
            Self.cache.setObject(thumbnail, forKey: url as NSURL)
        }
        
        await MainActor.run {
            self.thumbnail = loadedThumbnail
        }
    }
}

// MARK: - Page Thumbnail Generator
class PDFThumbnailGenerator {
    static let shared = PDFThumbnailGenerator()
    
    private let cache = NSCache<NSString, UIImage>()
    private let queue = DispatchQueue(label: "com.pdfsign.thumbnail", qos: .userInitiated)
    
    private init() {
        cache.countLimit = 100
    }
    
    func thumbnail(for url: URL, pageIndex: Int, size: CGSize, completion: @escaping (UIImage?) -> Void) {
        let cacheKey = "\(url.absoluteString)_\(pageIndex)_\(size.width)x\(size.height)" as NSString
        
        // 캐시 확인
        if let cached = cache.object(forKey: cacheKey) {
            completion(cached)
            return
        }
        
        // 백그라운드에서 생성
        queue.async { [weak self] in
            guard url.startAccessingSecurityScopedResource() else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            defer { url.stopAccessingSecurityScopedResource() }
            
            guard let document = PDFDocument(url: url),
                  let page = document.page(at: pageIndex) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            
            let thumbnailSize = CGSize(
                width: size.width * UIScreen.main.scale,
                height: size.height * UIScreen.main.scale
            )
            
            let thumbnail = page.thumbnail(of: thumbnailSize, for: .mediaBox)
            self?.cache.setObject(thumbnail, forKey: cacheKey)

            DispatchQueue.main.async {
                completion(thumbnail)
            }
        }
    }
    
    func clearCache() {
        cache.removeAllObjects()
    }
}

// MARK: - Async Thumbnail View
struct AsyncPDFThumbnail: View {
    let url: URL
    let pageIndex: Int
    let size: CGSize
    
    @State private var thumbnail: UIImage?
    @State private var isLoading = true
    
    var body: some View {
        ZStack {
            if let thumbnail = thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
            } else if isLoading {
                ProgressView()
                    .scaleEffect(0.8)
            } else {
                Image(systemName: "doc.fill")
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(Color(.systemGray6))
        .clipped()
        .onAppear {
            loadThumbnail()
        }
    }
    
    private func loadThumbnail() {
        PDFThumbnailGenerator.shared.thumbnail(for: url, pageIndex: pageIndex, size: size) { image in
            self.thumbnail = image
            self.isLoading = false
        }
    }
}

#Preview {
    VStack {
        PDFThumbnailView(
            url: URL(fileURLWithPath: "/"),
            size: CGSize(width: 100, height: 140)
        )
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    .padding()
}
