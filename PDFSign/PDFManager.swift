//
//  PDFManager.swift
//  PDFSign
//
//  PDF 파일 관리 (가져오기, 저장, 병합, 분할)
//

import SwiftUI
import PDFKit
import UniformTypeIdentifiers

@MainActor
class PDFManager: ObservableObject {
    @Published var recentFiles: [PDFFileItem] = []
    @Published var isProcessing: Bool = false
    
    @AppStorage("recentFilesData") private var recentFilesData: Data = Data()
    
    private let fileManager = FileManager.default
    private var documentsDirectory: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    
    init() {
        loadRecentFiles()
    }
    
    // MARK: - File Import
    func importPDF(from url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        do {
            let fileAttributes = try fileManager.attributesOfItem(atPath: url.path)
            let fileSize = fileAttributes[.size] as? Int64 ?? 0
            
            // 앱 문서 디렉토리로 복사
            let fileName = url.lastPathComponent
            let destinationURL = documentsDirectory.appendingPathComponent(fileName)
            
            // 이미 존재하면 덮어쓰기
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            
            try fileManager.copyItem(at: url, to: destinationURL)
            
            let pdfFile = PDFFileItem(
                id: UUID(),
                name: fileName,
                url: destinationURL,
                dateAdded: Date(),
                fileSize: fileSize
            )
            
            // 중복 체크 후 추가
            if !recentFiles.contains(where: { $0.name == fileName }) {
                recentFiles.insert(pdfFile, at: 0)
            } else {
                // 기존 항목 업데이트
                if let index = recentFiles.firstIndex(where: { $0.name == fileName }) {
                    recentFiles[index] = pdfFile
                }
            }
            
            saveRecentFiles()
            
        } catch {
            print("PDF 가져오기 실패: \(error.localizedDescription)")
        }
    }
    
    // MARK: - File Management
    func removeFile(_ file: PDFFileItem) {
        // 파일 시스템에서 삭제
        try? fileManager.removeItem(at: file.url)
        
        // 목록에서 제거
        recentFiles.removeAll { $0.id == file.id }
        saveRecentFiles()
    }
    
    func markAsModified(_ file: PDFFileItem) {
        if let index = recentFiles.firstIndex(where: { $0.id == file.id }) {
            recentFiles[index].isModified = true
            saveRecentFiles()
        }
    }
    
    // MARK: - PDF Operations
    func mergePDFs(_ files: [PDFFileItem], outputName: String) async -> URL? {
        isProcessing = true
        defer { isProcessing = false }
        
        let mergedDocument = PDFDocument()
        var pageIndex = 0
        
        for file in files {
            guard file.url.startAccessingSecurityScopedResource() else { continue }
            defer { file.url.stopAccessingSecurityScopedResource() }
            
            guard let document = PDFDocument(url: file.url) else { continue }
            
            for i in 0..<document.pageCount {
                if let page = document.page(at: i) {
                    mergedDocument.insert(page, at: pageIndex)
                    pageIndex += 1
                }
            }
        }
        
        let outputURL = documentsDirectory.appendingPathComponent("\(outputName).pdf")
        
        if mergedDocument.write(to: outputURL) {
            // 병합된 파일을 최근 파일에 추가
            let fileAttributes = try? fileManager.attributesOfItem(atPath: outputURL.path)
            let fileSize = fileAttributes?[.size] as? Int64 ?? 0
            
            let mergedFile = PDFFileItem(
                id: UUID(),
                name: "\(outputName).pdf",
                url: outputURL,
                dateAdded: Date(),
                fileSize: fileSize
            )
            
            await MainActor.run {
                recentFiles.insert(mergedFile, at: 0)
                saveRecentFiles()
            }
            
            return outputURL
        }
        
        return nil
    }
    
    func splitPDF(_ file: PDFFileItem, ranges: [(start: Int, end: Int)]) async -> [URL] {
        isProcessing = true
        defer { isProcessing = false }
        
        guard file.url.startAccessingSecurityScopedResource() else { return [] }
        defer { file.url.stopAccessingSecurityScopedResource() }
        
        guard let document = PDFDocument(url: file.url) else { return [] }
        
        var outputURLs: [URL] = []
        let baseName = file.name.replacingOccurrences(of: ".pdf", with: "")
        
        for (index, range) in ranges.enumerated() {
            let splitDocument = PDFDocument()
            
            for pageIndex in range.start...min(range.end, document.pageCount - 1) {
                if let page = document.page(at: pageIndex) {
                    splitDocument.insert(page, at: splitDocument.pageCount)
                }
            }
            
            let outputURL = documentsDirectory.appendingPathComponent("\(baseName)_part\(index + 1).pdf")
            
            if splitDocument.write(to: outputURL) {
                outputURLs.append(outputURL)
                
                // 분할된 파일을 최근 파일에 추가
                let fileAttributes = try? fileManager.attributesOfItem(atPath: outputURL.path)
                let fileSize = fileAttributes?[.size] as? Int64 ?? 0
                
                let splitFile = PDFFileItem(
                    id: UUID(),
                    name: "\(baseName)_part\(index + 1).pdf",
                    url: outputURL,
                    dateAdded: Date(),
                    fileSize: fileSize
                )
                
                await MainActor.run {
                    recentFiles.insert(splitFile, at: 0)
                }
            }
        }
        
        await MainActor.run {
            saveRecentFiles()
        }
        
        return outputURLs
    }
    
    // MARK: - Page Operations
    func extractPages(from file: PDFFileItem, pageIndices: [Int], outputName: String) async -> URL? {
        isProcessing = true
        defer { isProcessing = false }
        
        guard file.url.startAccessingSecurityScopedResource() else { return nil }
        defer { file.url.stopAccessingSecurityScopedResource() }
        
        guard let document = PDFDocument(url: file.url) else { return nil }
        
        let extractedDocument = PDFDocument()
        
        for (newIndex, pageIndex) in pageIndices.enumerated() {
            if let page = document.page(at: pageIndex) {
                extractedDocument.insert(page, at: newIndex)
            }
        }
        
        let outputURL = documentsDirectory.appendingPathComponent("\(outputName).pdf")
        
        if extractedDocument.write(to: outputURL) {
            return outputURL
        }
        
        return nil
    }
    
    func rotatePage(in document: PDFDocument, at pageIndex: Int, by degrees: Int) {
        guard let page = document.page(at: pageIndex) else { return }
        page.rotation = (page.rotation + degrees) % 360
    }
    
    func deletePage(from document: PDFDocument, at pageIndex: Int) {
        document.removePage(at: pageIndex)
    }
    
    // MARK: - Persistence
    private func loadRecentFiles() {
        if let decoded = try? JSONDecoder().decode([PDFFileItem].self, from: recentFilesData) {
            // 존재하는 파일만 필터링
            recentFiles = decoded.filter { fileManager.fileExists(atPath: $0.url.path) }
        }
    }
    
    private func saveRecentFiles() {
        if let encoded = try? JSONEncoder().encode(recentFiles) {
            recentFilesData = encoded
        }
    }
    
    // MARK: - Utilities
    func getPDFInfo(from url: URL) -> PDFInfo? {
        guard url.startAccessingSecurityScopedResource() else { return nil }
        defer { url.stopAccessingSecurityScopedResource() }
        
        guard let document = PDFDocument(url: url) else { return nil }
        
        let fileAttributes = try? fileManager.attributesOfItem(atPath: url.path)
        let fileSize = fileAttributes?[.size] as? Int64 ?? 0
        
        return PDFInfo(
            pageCount: document.pageCount,
            fileSize: fileSize,
            title: document.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String,
            author: document.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String,
            creationDate: document.documentAttributes?[PDFDocumentAttribute.creationDateAttribute] as? Date
        )
    }
}

// MARK: - PDF Info
struct PDFInfo {
    let pageCount: Int
    let fileSize: Int64
    let title: String?
    let author: String?
    let creationDate: Date?
    
    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}
