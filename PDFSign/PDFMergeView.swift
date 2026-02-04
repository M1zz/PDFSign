//
//  PDFMergeView.swift
//  PDFSign
//
//  PDF 병합 및 분할 화면
//

import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct PDFMergeView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var pdfManager: PDFManager
    
    @State private var selectedFiles: [PDFFileItem] = []
    @State private var outputName = "병합된_문서"
    @State private var showingFilePicker = false
    @State private var showingProgress = false
    @State private var showingSuccess = false
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 선택된 파일 목록
                if selectedFiles.isEmpty {
                    emptyStateView
                } else {
                    fileListView
                }
                
                // 하단 설정 및 버튼
                bottomSection
            }
            .navigationTitle("PDF 병합")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") { dismiss() }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingFilePicker = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingFilePicker) {
                DocumentPicker(types: [.pdf]) { url in
                    addFile(from: url)
                }
            }
            .overlay {
                if showingProgress {
                    ProgressOverlay()
                }
            }
            .alert("병합 완료", isPresented: $showingSuccess) {
                Button("확인") { dismiss() }
            } message: {
                Text("\(outputName).pdf 파일이 생성되었습니다.")
            }
            .alert("오류", isPresented: .init(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("확인") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "doc.on.doc")
                .font(.system(size: 60))
                .foregroundStyle(.tertiary)
            
            VStack(spacing: 8) {
                Text("병합할 PDF 파일 추가")
                    .font(.title3)
                    .fontWeight(.semibold)
                
                Text("2개 이상의 PDF 파일을 추가하여\n하나로 병합할 수 있습니다")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            Button {
                showingFilePicker = true
            } label: {
                Label("PDF 파일 추가", systemImage: "plus.circle.fill")
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            
            Spacer()
        }
        .padding()
    }
    
    private var fileListView: some View {
        List {
            Section {
                ForEach(selectedFiles) { file in
                    MergeFileRow(file: file)
                }
                .onMove(perform: moveFiles)
                .onDelete(perform: deleteFiles)
            } header: {
                HStack {
                    Text("파일 순서 (드래그로 변경)")
                    Spacer()
                    Text("\(selectedFiles.count)개 파일")
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("위에서 아래 순서대로 병합됩니다")
            }
            
            // 최근 파일에서 추가
            if !pdfManager.recentFiles.isEmpty {
                Section("최근 파일에서 추가") {
                    ForEach(pdfManager.recentFiles.filter { file in
                        !selectedFiles.contains(where: { $0.id == file.id })
                    }.prefix(5)) { file in
                        Button {
                            selectedFiles.append(file)
                        } label: {
                            HStack {
                                Image(systemName: "doc.fill")
                                    .foregroundStyle(.blue)
                                Text(file.name)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "plus.circle")
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(.active))
    }
    
    private var bottomSection: some View {
        VStack(spacing: 16) {
            Divider()
            
            // 출력 파일명
            HStack {
                Text("파일명")
                    .foregroundStyle(.secondary)
                TextField("파일명", text: $outputName)
                    .textFieldStyle(.roundedBorder)
                Text(".pdf")
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            
            // 병합 버튼
            Button {
                performMerge()
            } label: {
                HStack {
                    Image(systemName: "doc.on.doc.fill")
                    Text("PDF 병합")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(selectedFiles.count >= 2 ? Color.blue : Color.gray)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled(selectedFiles.count < 2)
            .padding(.horizontal)
            .padding(.bottom)
        }
        .background(Color(.systemBackground))
    }
    
    private func addFile(from url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        let fileAttributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        let fileSize = fileAttributes?[.size] as? Int64 ?? 0
        
        let file = PDFFileItem(
            id: UUID(),
            name: url.lastPathComponent,
            url: url,
            dateAdded: Date(),
            fileSize: fileSize
        )
        
        selectedFiles.append(file)
    }
    
    private func moveFiles(from source: IndexSet, to destination: Int) {
        selectedFiles.move(fromOffsets: source, toOffset: destination)
    }
    
    private func deleteFiles(at offsets: IndexSet) {
        selectedFiles.remove(atOffsets: offsets)
    }
    
    private func performMerge() {
        showingProgress = true
        
        Task {
            if let _ = await pdfManager.mergePDFs(selectedFiles, outputName: outputName) {
                await MainActor.run {
                    showingProgress = false
                    showingSuccess = true
                }
            } else {
                await MainActor.run {
                    showingProgress = false
                    errorMessage = "PDF 병합에 실패했습니다."
                }
            }
        }
    }
}

// MARK: - Merge File Row
struct MergeFileRow: View {
    let file: PDFFileItem
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
            
            PDFThumbnailView(url: file.url, size: CGSize(width: 40, height: 52))
                .clipShape(RoundedRectangle(cornerRadius: 4))
            
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                    .font(.subheadline)
                    .lineLimit(1)
                
                Text(file.formattedSize)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Progress Overlay
struct ProgressOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.5)
                
                Text("병합 중...")
                    .font(.headline)
            }
            .padding(32)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

// MARK: - PDF Split View
struct PDFSplitView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var pdfManager: PDFManager
    
    let file: PDFFileItem
    
    @State private var splitMode: SplitMode = .range
    @State private var startPage = 1
    @State private var endPage = 1
    @State private var pageCount = 0
    @State private var showingProgress = false
    @State private var showingSuccess = false
    
    enum SplitMode: String, CaseIterable {
        case range = "페이지 범위"
        case everyPage = "페이지별 분할"
        case half = "절반으로 분할"
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("분할 방식") {
                    Picker("분할 방식", selection: $splitMode) {
                        ForEach(SplitMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                
                if splitMode == .range {
                    Section("페이지 범위") {
                        Stepper("시작: \(startPage)페이지", value: $startPage, in: 1...pageCount)
                        Stepper("끝: \(endPage)페이지", value: $endPage, in: startPage...pageCount)
                    }
                }
                
                Section {
                    HStack {
                        Text("총 페이지")
                        Spacer()
                        Text("\(pageCount)페이지")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("PDF 분할")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") { dismiss() }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("분할") {
                        performSplit()
                    }
                }
            }
            .onAppear {
                loadPDFInfo()
            }
            .overlay {
                if showingProgress {
                    ProgressOverlay()
                }
            }
            .alert("분할 완료", isPresented: $showingSuccess) {
                Button("확인") { dismiss() }
            }
        }
    }
    
    private func loadPDFInfo() {
        guard file.url.startAccessingSecurityScopedResource() else { return }
        defer { file.url.stopAccessingSecurityScopedResource() }
        
        if let document = PDFDocument(url: file.url) {
            pageCount = document.pageCount
            endPage = pageCount
        }
    }
    
    private func performSplit() {
        showingProgress = true
        
        Task {
            var ranges: [(start: Int, end: Int)] = []
            
            switch splitMode {
            case .range:
                ranges = [(startPage - 1, endPage - 1)]
            case .everyPage:
                ranges = (0..<pageCount).map { ($0, $0) }
            case .half:
                let mid = pageCount / 2
                ranges = [(0, mid - 1), (mid, pageCount - 1)]
            }
            
            let _ = await pdfManager.splitPDF(file, ranges: ranges)
            
            await MainActor.run {
                showingProgress = false
                showingSuccess = true
            }
        }
    }
}

#Preview {
    PDFMergeView()
        .environmentObject(PDFManager())
}
