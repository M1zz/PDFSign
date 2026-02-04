//
//  ContentView.swift
//  PDFSign
//
//  메인 화면 - PDF 파일 목록 및 관리
//

import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var pdfManager: PDFManager
    @EnvironmentObject var signatureManager: SignatureManager
    
    @State private var showingFilePicker = false
    @State private var showingMergeView = false
    @State private var showingSettings = false
    @State private var selectedPDF: PDFFileItem?
    @State private var searchText = ""
    
    var filteredFiles: [PDFFileItem] {
        if searchText.isEmpty {
            return pdfManager.recentFiles
        }
        return pdfManager.recentFiles.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if pdfManager.recentFiles.isEmpty {
                    EmptyStateView(showingFilePicker: $showingFilePicker)
                } else {
                    fileListView
                }
            }
            .navigationTitle("PDF Sign")
            .searchable(text: $searchText, prompt: "PDF 검색")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
                
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        showingMergeView = true
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    
                    Button {
                        showingFilePicker = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingFilePicker) {
                DocumentPicker(types: [.pdf]) { url in
                    pdfManager.importPDF(from: url)
                }
            }
            .sheet(isPresented: $showingMergeView) {
                PDFMergeView()
            }
            .sheet(isPresented: $showingSettings) {
                NavigationStack {
                    SettingsView()
                }
            }
            .fullScreenCover(item: $selectedPDF) { pdfFile in
                PDFViewerView(pdfFile: pdfFile)
            }
        }
    }
    
    private var fileListView: some View {
        List {
            // 빠른 작업 섹션
            Section {
                HStack(spacing: 12) {
                    QuickActionButton(
                        icon: "doc.badge.plus",
                        title: "PDF 열기",
                        color: .blue
                    ) {
                        showingFilePicker = true
                    }
                    
                    QuickActionButton(
                        icon: "doc.on.doc.fill",
                        title: "PDF 병합",
                        color: .purple
                    ) {
                        showingMergeView = true
                    }
                    
                    QuickActionButton(
                        icon: "signature",
                        title: "서명 관리",
                        color: .green
                    ) {
                        showingSettings = true
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            
            // 최근 파일 섹션
            Section("최근 파일") {
                ForEach(filteredFiles) { file in
                    PDFFileRow(file: file)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedPDF = file
                        }
                }
                .onDelete(perform: deleteFiles)
            }
        }
        .listStyle(.insetGrouped)
    }
    
    private func deleteFiles(at offsets: IndexSet) {
        for index in offsets {
            let file = filteredFiles[index]
            pdfManager.removeFile(file)
        }
    }
}

// MARK: - Empty State View
struct EmptyStateView: View {
    @Binding var showingFilePicker: Bool
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 80))
                .foregroundStyle(.tertiary)
            
            VStack(spacing: 8) {
                Text("PDF 파일이 없습니다")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("PDF 파일을 열어 서명하고\n주석을 추가해 보세요")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            Button {
                showingFilePicker = true
            } label: {
                Label("PDF 열기", systemImage: "doc.badge.plus")
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

// MARK: - Quick Action Button
struct QuickActionButton: View {
    let icon: String
    let title: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                    .frame(width: 50, height: 50)
                    .background(color.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - PDF File Row
struct PDFFileRow: View {
    let file: PDFFileItem
    
    var body: some View {
        HStack(spacing: 12) {
            // 썸네일
            PDFThumbnailView(url: file.url, size: CGSize(width: 50, height: 65))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
            
            // 파일 정보
            VStack(alignment: .leading, spacing: 4) {
                Text(file.name)
                    .font(.headline)
                    .lineLimit(1)
                
                HStack(spacing: 8) {
                    Label(file.formattedSize, systemImage: "doc")
                    Label(file.formattedDate, systemImage: "clock")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            // 편집됨 표시
            if file.isModified {
                Image(systemName: "pencil.circle.fill")
                    .foregroundStyle(.orange)
            }
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Document Picker
struct DocumentPicker: UIViewControllerRepresentable {
    let types: [UTType]
    let onPick: (URL) -> Void
    
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }
    
    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void
        
        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }
        
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(PDFManager())
        .environmentObject(SignatureManager())
}
