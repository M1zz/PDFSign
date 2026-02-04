//
//  SettingsView.swift
//  PDFSign
//
//  앱 설정 화면
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var signatureManager: SignatureManager
    @EnvironmentObject var pdfManager: PDFManager
    
    @AppStorage("defaultColor") private var defaultColorHex = "FF0000"
    @AppStorage("defaultStrokeWidth") private var defaultStrokeWidth: Double = 3.0
    @AppStorage("autoSave") private var autoSave = true
    @AppStorage("showPageNumbers") private var showPageNumbers = true
    
    @State private var showingClearDataAlert = false
    
    var body: some View {
        Form {
            // 서명 관리
            Section {
                NavigationLink {
                    SignatureManagementView()
                } label: {
                    HStack {
                        Label("서명 관리", systemImage: "signature")
                        Spacer()
                        Text("\(signatureManager.signatures.count)개")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("서명")
            } footer: {
                Text("자주 사용하는 서명을 저장하고 관리합니다.")
            }
            
            // 기본 설정
            Section("기본 설정") {
                HStack {
                    Label("기본 펜 굵기", systemImage: "pencil.tip")
                    Spacer()
                    Text("\(Int(defaultStrokeWidth))pt")
                        .foregroundStyle(.secondary)
                }
                Slider(value: $defaultStrokeWidth, in: 1...10, step: 1)
                
                Toggle(isOn: $autoSave) {
                    Label("자동 저장", systemImage: "arrow.triangle.2.circlepath")
                }
                
                Toggle(isOn: $showPageNumbers) {
                    Label("페이지 번호 표시", systemImage: "number")
                }
            }
            
            // 저장 공간
            Section("저장 공간") {
                HStack {
                    Label("최근 파일", systemImage: "doc.fill")
                    Spacer()
                    Text("\(pdfManager.recentFiles.count)개")
                        .foregroundStyle(.secondary)
                }
                
                HStack {
                    Label("저장된 서명", systemImage: "signature")
                    Spacer()
                    Text("\(signatureManager.signatures.count)개")
                        .foregroundStyle(.secondary)
                }
                
                Button(role: .destructive) {
                    showingClearDataAlert = true
                } label: {
                    Label("모든 데이터 삭제", systemImage: "trash")
                }
            }
            
            // 정보
            Section("정보") {
                HStack {
                    Text("버전")
                    Spacer()
                    Text("1.0.0")
                        .foregroundStyle(.secondary)
                }
                
                Link(destination: URL(string: "mailto:support@leeo.app")!) {
                    Label("문의하기", systemImage: "envelope")
                }
                
                Link(destination: URL(string: "https://leeo.app/privacy")!) {
                    Label("개인정보 처리방침", systemImage: "hand.raised.fill")
                }
                
                Link(destination: URL(string: "https://leeo.app/terms")!) {
                    Label("이용약관", systemImage: "doc.text")
                }
            }
            
            // 앱 특징
            Section {
                FeatureRow(
                    icon: "dollarsign.circle",
                    title: "일회성 결제",
                    description: "구독 없이 한 번 구매로 영구 사용"
                )
                
                FeatureRow(
                    icon: "lock.shield",
                    title: "프라이버시 보호",
                    description: "모든 파일은 기기에서만 처리됩니다"
                )
                
                FeatureRow(
                    icon: "icloud.slash",
                    title: "오프라인 사용",
                    description: "인터넷 연결 없이도 사용 가능"
                )
            } header: {
                Text("PDF Sign의 특징")
            }
        }
        .navigationTitle("설정")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("완료") { dismiss() }
            }
        }
        .alert("데이터 삭제", isPresented: $showingClearDataAlert) {
            Button("취소", role: .cancel) {}
            Button("삭제", role: .destructive) {
                clearAllData()
            }
        } message: {
            Text("최근 파일 목록과 저장된 서명이 모두 삭제됩니다. 이 작업은 되돌릴 수 없습니다.")
        }
    }
    
    private func clearAllData() {
        // 최근 파일 목록 삭제
        for file in pdfManager.recentFiles {
            pdfManager.removeFile(file)
        }
        
        // 서명 삭제
        signatureManager.clearAllSignatures()
    }
}

// MARK: - Feature Row
struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.blue)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - About View
struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // 앱 아이콘 및 이름
                VStack(spacing: 16) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 80))
                        .foregroundStyle(.blue)
                    
                    VStack(spacing: 4) {
                        Text("PDF Sign")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("버전 1.0.0")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 32)
                
                // 설명
                VStack(alignment: .leading, spacing: 16) {
                    Text("PDF Sign은 PDF 문서에 서명하고 주석을 추가할 수 있는 간단하고 강력한 앱입니다.")
                        .font(.body)
                    
                    Text("일회성 결제로 모든 기능을 영구적으로 사용할 수 있으며, 구독료 걱정 없이 마음껏 사용하세요.")
                        .font(.body)
                }
                .padding(.horizontal)
                
                // 기능 목록
                VStack(alignment: .leading, spacing: 12) {
                    Text("주요 기능")
                        .font(.headline)
                    
                    FeatureItem(icon: "signature", text: "전자 서명 저장 및 삽입")
                    FeatureItem(icon: "pencil.tip", text: "펜 및 형광펜 주석")
                    FeatureItem(icon: "textformat", text: "텍스트 및 날짜 삽입")
                    FeatureItem(icon: "doc.on.doc", text: "PDF 병합 및 분할")
                    FeatureItem(icon: "lock.shield", text: "완전한 오프라인 작동")
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
                
                Spacer()
            }
        }
        .navigationTitle("정보")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FeatureItem: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(.blue)
                .frame(width: 24)
            Text(text)
                .font(.subheadline)
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
            .environmentObject(SignatureManager())
            .environmentObject(PDFManager())
    }
}
