//
//  SignatureManager.swift
//  PDFSign
//
//  서명 저장 및 관리
//

import SwiftUI

@MainActor
class SignatureManager: ObservableObject {
    @Published var signatures: [SignatureItem] = []
    
    @AppStorage("signaturesData") private var signaturesData: Data = Data()
    
    init() {
        loadSignatures()
    }
    
    // MARK: - Signature Management
    func addSignature(_ signature: SignatureItem) {
        signatures.insert(signature, at: 0)
        
        // 최대 10개까지만 저장
        if signatures.count > 10 {
            signatures = Array(signatures.prefix(10))
        }
        
        saveSignatures()
    }
    
    func removeSignature(_ signature: SignatureItem) {
        signatures.removeAll { $0.id == signature.id }
        saveSignatures()
    }
    
    func updateSignature(_ signature: SignatureItem) {
        if let index = signatures.firstIndex(where: { $0.id == signature.id }) {
            signatures[index] = signature
            saveSignatures()
        }
    }
    
    func renameSignature(_ signature: SignatureItem, newName: String) {
        if let index = signatures.firstIndex(where: { $0.id == signature.id }) {
            var updated = signature
            updated.name = newName
            signatures[index] = updated
            saveSignatures()
        }
    }
    
    func moveSignature(from source: IndexSet, to destination: Int) {
        signatures.move(fromOffsets: source, toOffset: destination)
        saveSignatures()
    }
    
    // MARK: - Default Signature
    var defaultSignature: SignatureItem? {
        signatures.first
    }
    
    func setAsDefault(_ signature: SignatureItem) {
        guard let index = signatures.firstIndex(where: { $0.id == signature.id }) else { return }
        let item = signatures.remove(at: index)
        signatures.insert(item, at: 0)
        saveSignatures()
    }
    
    // MARK: - Persistence
    private func loadSignatures() {
        if let decoded = try? JSONDecoder().decode([SignatureItem].self, from: signaturesData) {
            signatures = decoded
        }
    }
    
    private func saveSignatures() {
        if let encoded = try? JSONEncoder().encode(signatures) {
            signaturesData = encoded
        }
    }
    
    // MARK: - Import/Export
    func exportSignature(_ signature: SignatureItem) -> Data? {
        return try? JSONEncoder().encode(signature)
    }
    
    func importSignature(from data: Data) -> Bool {
        guard let signature = try? JSONDecoder().decode(SignatureItem.self, from: data) else {
            return false
        }
        
        // 새 ID로 추가
        var newSignature = signature
        newSignature.id = UUID()
        newSignature.dateCreated = Date()
        
        addSignature(newSignature)
        return true
    }
    
    // MARK: - Clear All
    func clearAllSignatures() {
        signatures.removeAll()
        saveSignatures()
    }
}
