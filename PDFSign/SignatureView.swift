//
//  SignatureView.swift
//  PDFSign
//
//  서명 생성 및 편집
//

import SwiftUI
import PencilKit

struct SignatureCreatorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var canvasView = PKCanvasView()
    @State private var signatureName = "내 서명"
    @State private var showingClearAlert = false
    
    let onSave: (SignatureItem) -> Void
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 서명 캔버스
                SignatureCanvasView(canvasView: $canvasView)
                    .frame(height: 200)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                    .padding()
                
                // 안내 텍스트
                Text("위 영역에 서명해 주세요")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                Spacer()
                
                // 이름 입력
                VStack(alignment: .leading, spacing: 8) {
                    Text("서명 이름")
                        .font(.headline)
                    
                    TextField("서명 이름", text: $signatureName)
                        .textFieldStyle(.roundedBorder)
                }
                .padding()
                
                // 버튼들
                HStack(spacing: 16) {
                    Button {
                        showingClearAlert = true
                    } label: {
                        Label("지우기", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .foregroundStyle(.red)
                    
                    Button {
                        saveSignature()
                    } label: {
                        Label("저장", systemImage: "checkmark")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(canvasView.drawing.bounds.isEmpty)
                }
                .padding()
            }
            .navigationTitle("새 서명")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") { dismiss() }
                }
            }
            .alert("서명 지우기", isPresented: $showingClearAlert) {
                Button("취소", role: .cancel) {}
                Button("지우기", role: .destructive) {
                    canvasView.drawing = PKDrawing()
                }
            } message: {
                Text("서명을 지우시겠습니까?")
            }
        }
    }
    
    private func saveSignature() {
        // 캔버스에서 이미지 추출
        let bounds = canvasView.drawing.bounds
        guard !bounds.isEmpty else { return }
        
        let image = canvasView.drawing.image(from: bounds, scale: 2.0)
        
        // 배경 투명하게 처리
        guard let imageData = image.pngData() else { return }
        
        let signature = SignatureItem(
            id: UUID(),
            name: signatureName,
            imageData: imageData,
            dateCreated: Date()
        )
        
        onSave(signature)
        dismiss()
    }
}

// MARK: - Signature Canvas View
struct SignatureCanvasView: UIViewRepresentable {
    @Binding var canvasView: PKCanvasView
    
    func makeUIView(context: Context) -> PKCanvasView {
        canvasView.tool = PKInkingTool(.pen, color: .black, width: 3)
        canvasView.backgroundColor = .clear
        canvasView.isOpaque = false
        canvasView.drawingPolicy = .anyInput
        return canvasView
    }
    
    func updateUIView(_ uiView: PKCanvasView, context: Context) {}
}

// MARK: - Signature Management View
struct SignatureManagementView: View {
    @EnvironmentObject var signatureManager: SignatureManager
    @State private var showingCreator = false
    @State private var signatureToDelete: SignatureItem?
    
    var body: some View {
        List {
            Section {
                Button {
                    showingCreator = true
                } label: {
                    Label("새 서명 만들기", systemImage: "plus.circle.fill")
                }
            }
            
            Section("저장된 서명") {
                if signatureManager.signatures.isEmpty {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(systemName: "signature")
                                .font(.largeTitle)
                                .foregroundStyle(.tertiary)
                            Text("저장된 서명이 없습니다")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 32)
                        Spacer()
                    }
                } else {
                    ForEach(signatureManager.signatures) { signature in
                        SignatureListRow(signature: signature)
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            signatureToDelete = signatureManager.signatures[index]
                        }
                    }
                }
            }
        }
        .navigationTitle("서명 관리")
        .sheet(isPresented: $showingCreator) {
            SignatureCreatorView { signature in
                signatureManager.addSignature(signature)
            }
        }
        .alert("서명 삭제", isPresented: .init(
            get: { signatureToDelete != nil },
            set: { if !$0 { signatureToDelete = nil } }
        )) {
            Button("취소", role: .cancel) { signatureToDelete = nil }
            Button("삭제", role: .destructive) {
                if let signature = signatureToDelete {
                    signatureManager.removeSignature(signature)
                    signatureToDelete = nil
                }
            }
        } message: {
            Text("이 서명을 삭제하시겠습니까?")
        }
    }
}

struct SignatureListRow: View {
    let signature: SignatureItem
    
    var body: some View {
        HStack(spacing: 16) {
            if let image = UIImage(data: signature.imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 40)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(signature.name)
                    .font(.headline)
                
                Text(signature.dateCreated.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    SignatureCreatorView { _ in }
}
