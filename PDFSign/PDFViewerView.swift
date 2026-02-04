//
//  PDFViewerView.swift
//  PDFSign
//
//  PDF 뷰어 및 편집 화면
//

import SwiftUI
import PDFKit
import PencilKit

struct PDFViewerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var pdfManager: PDFManager
    @EnvironmentObject var signatureManager: SignatureManager
    
    let pdfFile: PDFFileItem
    
    @State private var pdfDocument: PDFDocument?
    @State private var currentPage: Int = 0
    @State private var totalPages: Int = 0
    @State private var selectedTool: AnnotationTool = .none
    @State private var showingSignaturePicker = false
    @State private var showingSignatureCreator = false
    @State private var showingTextInput = false
    @State private var showingColorPicker = false
    @State private var showingShareSheet = false
    @State private var showingPageThumbnails = false
    @State private var pendingSignature: SignatureItem?
    @State private var pendingText: String = ""
    @State private var selectedColor: Color = .red
    @State private var strokeWidth: CGFloat = 3.0
    @State private var textToAdd: String = ""
    @State private var isAddingDate = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                // PDF 뷰
                PDFKitView(
                    document: $pdfDocument,
                    selectedTool: $selectedTool,
                    selectedColor: $selectedColor,
                    strokeWidth: $strokeWidth,
                    pendingSignature: $pendingSignature,
                    pendingText: $pendingText,
                    currentPage: $currentPage,
                    totalPages: $totalPages
                )
                .ignoresSafeArea(edges: .bottom)
                
                // 하단 도구 모음
                VStack {
                    Spacer()
                    AnnotationToolbar(
                        selectedTool: $selectedTool,
                        selectedColor: $selectedColor,
                        strokeWidth: $strokeWidth,
                        onSignature: { showingSignaturePicker = true },
                        onText: { showingTextInput = true },
                        onDate: { insertDate() },
                        onColor: { showingColorPicker = true }
                    )
                }
            }
            .navigationTitle(pdfFile.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("닫기") {
                        dismiss()
                    }
                }
                
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        showingPageThumbnails = true
                    } label: {
                        Image(systemName: "square.grid.2x2")
                    }
                    
                    Button {
                        savePDF()
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    
                    Button {
                        showingShareSheet = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
            .onAppear {
                loadPDF()
            }
            .sheet(isPresented: $showingSignaturePicker) {
                SignaturePickerSheet(
                    onSelectSignature: { signature in
                        pendingSignature = signature
                        selectedTool = .signature
                    },
                    onCreateNew: {
                        showingSignaturePicker = false
                        showingSignatureCreator = true
                    }
                )
                .presentationDetents([.medium])
            }
            .sheet(isPresented: $showingSignatureCreator) {
                SignatureCreatorView { signature in
                    signatureManager.addSignature(signature)
                    pendingSignature = signature
                    selectedTool = .signature
                }
            }
            .sheet(isPresented: $showingTextInput) {
                TextInputSheet(text: $textToAdd) {
                    if !textToAdd.isEmpty {
                        pendingText = textToAdd
                        selectedTool = .text
                        textToAdd = ""
                    }
                }
                .presentationDetents([.height(200)])
            }
            .sheet(isPresented: $showingColorPicker) {
                ColorPickerSheet(selectedColor: $selectedColor, strokeWidth: $strokeWidth)
                    .presentationDetents([.height(300)])
            }
            .sheet(isPresented: $showingPageThumbnails) {
                PageThumbnailsView(
                    document: pdfDocument,
                    currentPage: $currentPage
                )
            }
            .sheet(isPresented: $showingShareSheet) {
                if let document = pdfDocument,
                   let data = document.dataRepresentation() {
                    ShareSheet(items: [data])
                }
            }
        }
    }
    
    private func loadPDF() {
        guard pdfFile.url.startAccessingSecurityScopedResource() else { return }
        defer { pdfFile.url.stopAccessingSecurityScopedResource() }
        
        if let document = PDFDocument(url: pdfFile.url) {
            pdfDocument = document
            totalPages = document.pageCount
        }
    }
    
    private func savePDF() {
        guard let document = pdfDocument else { return }
        
        let fileManager = FileManager.default
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileName = pdfFile.name.replacingOccurrences(of: ".pdf", with: "_signed.pdf")
        let savePath = documentsPath.appendingPathComponent(fileName)
        
        if document.write(to: savePath) {
            pdfManager.markAsModified(pdfFile)
            // 저장 성공 피드백
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
    }
    
    private func insertDate() {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy년 M월 d일"
        pendingText = formatter.string(from: Date())
        selectedTool = .text
    }
}

// MARK: - PDFKit View (UIViewRepresentable)
struct PDFKitView: UIViewRepresentable {
    @Binding var document: PDFDocument?
    @Binding var selectedTool: AnnotationTool
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    @Binding var pendingSignature: SignatureItem?
    @Binding var pendingText: String
    @Binding var currentPage: Int
    @Binding var totalPages: Int
    
    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = .systemGray6
        
        // 탭 제스처 추가
        let tapGesture = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        pdfView.addGestureRecognizer(tapGesture)
        
        // 페이지 변경 알림
        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.pageChanged(_:)),
            name: .PDFViewPageChanged,
            object: pdfView
        )
        
        return pdfView
    }
    
    func updateUIView(_ pdfView: PDFView, context: Context) {
        if pdfView.document !== document {
            pdfView.document = document
        }
        context.coordinator.selectedTool = selectedTool
        context.coordinator.selectedColor = UIColor(selectedColor)
        context.coordinator.strokeWidth = strokeWidth
        context.coordinator.pendingSignature = pendingSignature
        context.coordinator.pendingText = pendingText
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject {
        var parent: PDFKitView
        var selectedTool: AnnotationTool = .none
        var selectedColor: UIColor = .red
        var strokeWidth: CGFloat = 3.0
        var pendingSignature: SignatureItem?
        var pendingText: String = ""
        
        init(_ parent: PDFKitView) {
            self.parent = parent
        }
        
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let pdfView = gesture.view as? PDFView,
                  let document = pdfView.document else { return }
            
            let location = gesture.location(in: pdfView)
            guard let page = pdfView.page(for: location, nearest: true) else { return }
            let pagePoint = pdfView.convert(location, to: page)
            
            switch selectedTool {
            case .signature:
                addSignature(at: pagePoint, on: page)
            case .text:
                addText(at: pagePoint, on: page)
            case .highlight:
                // 하이라이트는 선택 영역에 적용
                break
            case .pen, .none:
                break
            }
        }
        
        private func addSignature(at point: CGPoint, on page: PDFPage) {
            guard let signature = pendingSignature,
                  let signatureImage = UIImage(data: signature.imageData) else { return }

            let bounds = CGRect(x: point.x - 75, y: point.y - 25, width: 150, height: 50)
            let stampAnnotation = ImageStampAnnotation(bounds: bounds, image: signatureImage)

            page.addAnnotation(stampAnnotation)
            parent.pendingSignature = nil
            parent.selectedTool = .none

            // 햅틱 피드백
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
        }
        
        private func addText(at point: CGPoint, on page: PDFPage) {
            guard !pendingText.isEmpty else { return }
            
            let textAnnotation = PDFAnnotation(
                bounds: CGRect(x: point.x, y: point.y - 10, width: 200, height: 20),
                forType: .freeText,
                withProperties: nil
            )
            
            textAnnotation.contents = pendingText
            textAnnotation.font = UIFont.systemFont(ofSize: 14)
            textAnnotation.fontColor = selectedColor
            textAnnotation.color = .clear
            
            page.addAnnotation(textAnnotation)
            parent.pendingText = ""
            parent.selectedTool = .none
            
            // 햅틱 피드백
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
        }
        
        @objc func pageChanged(_ notification: Notification) {
            guard let pdfView = notification.object as? PDFView,
                  let currentPage = pdfView.currentPage,
                  let document = pdfView.document else { return }

            let pageIndex = document.index(for: currentPage)

            DispatchQueue.main.async {
                self.parent.currentPage = pageIndex
            }
        }
    }
}

// MARK: - Signature Picker Sheet
struct SignaturePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var signatureManager: SignatureManager
    
    let onSelectSignature: (SignatureItem) -> Void
    let onCreateNew: () -> Void
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if signatureManager.signatures.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "signature")
                            .font(.system(size: 50))
                            .foregroundStyle(.tertiary)
                        Text("저장된 서명이 없습니다")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(signatureManager.signatures) { signature in
                                SignatureCard(signature: signature) {
                                    onSelectSignature(signature)
                                    dismiss()
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                
                Button {
                    onCreateNew()
                } label: {
                    Label("새 서명 만들기", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
            .navigationTitle("서명 선택")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

struct SignatureCard: View {
    let signature: SignatureItem
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            VStack {
                if let image = UIImage(data: signature.imageData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 150, height: 60)
                }
                
                Text(signature.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
        }
    }
}

// MARK: - Text Input Sheet
struct TextInputSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var text: String
    let onConfirm: () -> Void
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                TextField("텍스트 입력", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal)
                
                HStack {
                    Button("오늘 날짜") {
                        let formatter = DateFormatter()
                        formatter.dateFormat = "yyyy년 M월 d일"
                        text = formatter.string(from: Date())
                    }
                    .buttonStyle(.bordered)
                    
                    Spacer()
                    
                    Button("삽입") {
                        onConfirm()
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(text.isEmpty)
                }
                .padding(.horizontal)
            }
            .navigationTitle("텍스트 추가")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("취소") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Color Picker Sheet
struct ColorPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    
    let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .black]
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // 색상 선택
                VStack(alignment: .leading, spacing: 12) {
                    Text("색상")
                        .font(.headline)
                    
                    HStack(spacing: 16) {
                        ForEach(colors, id: \.self) { color in
                            Circle()
                                .fill(color)
                                .frame(width: 40, height: 40)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary, lineWidth: selectedColor == color ? 3 : 0)
                                )
                                .onTapGesture {
                                    selectedColor = color
                                }
                        }
                    }
                }
                
                // 굵기 선택
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("굵기")
                            .font(.headline)
                        Spacer()
                        Text("\(Int(strokeWidth))pt")
                            .foregroundStyle(.secondary)
                    }
                    
                    Slider(value: $strokeWidth, in: 1...10, step: 1)
                    
                    // 미리보기
                    RoundedRectangle(cornerRadius: strokeWidth / 2)
                        .fill(selectedColor)
                        .frame(height: strokeWidth)
                        .padding(.vertical, 8)
                }
                
                Spacer()
            }
            .padding()
            .navigationTitle("펜 설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("완료") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Page Thumbnails View
struct PageThumbnailsView: View {
    @Environment(\.dismiss) private var dismiss
    let document: PDFDocument?
    @Binding var currentPage: Int
    
    let columns = [GridItem(.adaptive(minimum: 100))]
    
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    if let document = document {
                        ForEach(0..<document.pageCount, id: \.self) { index in
                            PageThumbnailCell(
                                document: document,
                                pageIndex: index,
                                isSelected: currentPage == index
                            )
                            .onTapGesture {
                                currentPage = index
                                dismiss()
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("페이지")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

struct PageThumbnailCell: View {
    let document: PDFDocument
    let pageIndex: Int
    let isSelected: Bool
    
    var body: some View {
        VStack(spacing: 4) {
            if let page = document.page(at: pageIndex) {
                Image(uiImage: page.thumbnail(of: CGSize(width: 100, height: 140), for: .mediaBox))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 140)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isSelected ? Color.blue : Color.gray.opacity(0.3), lineWidth: isSelected ? 3 : 1)
                    )
                    .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
            }
            
            Text("\(pageIndex + 1)")
                .font(.caption)
                .foregroundStyle(isSelected ? .blue : .secondary)
        }
    }
}

// MARK: - Share Sheet
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Image Stamp Annotation
class ImageStampAnnotation: PDFAnnotation {
    var image: UIImage?

    init(bounds: CGRect, image: UIImage) {
        self.image = image
        super.init(bounds: bounds, forType: .stamp, withProperties: nil)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func draw(with box: PDFDisplayBox, in context: CGContext) {
        guard let image = image, let cgImage = image.cgImage else {
            super.draw(with: box, in: context)
            return
        }

        context.saveGState()
        context.draw(cgImage, in: bounds)
        context.restoreGState()
    }
}

#Preview {
    PDFViewerView(pdfFile: PDFFileItem(
        id: UUID(),
        name: "Sample.pdf",
        url: URL(fileURLWithPath: "/"),
        dateAdded: Date(),
        fileSize: 1024
    ))
    .environmentObject(PDFManager())
    .environmentObject(SignatureManager())
}
