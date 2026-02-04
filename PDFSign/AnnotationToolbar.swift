//
//  AnnotationToolbar.swift
//  PDFSign
//
//  PDF 주석 도구 모음
//

import SwiftUI

enum AnnotationTool: String, CaseIterable {
    case none = "없음"
    case pen = "펜"
    case highlight = "형광펜"
    case text = "텍스트"
    case signature = "서명"
    
    var icon: String {
        switch self {
        case .none: return "hand.point.up"
        case .pen: return "pencil.tip"
        case .highlight: return "highlighter"
        case .text: return "textformat"
        case .signature: return "signature"
        }
    }
    
    var color: Color {
        switch self {
        case .none: return .gray
        case .pen: return .blue
        case .highlight: return .yellow
        case .text: return .green
        case .signature: return .purple
        }
    }
}

struct AnnotationToolbar: View {
    @Binding var selectedTool: AnnotationTool
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    
    let onSignature: () -> Void
    let onText: () -> Void
    let onDate: () -> Void
    let onColor: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            // 도구 선택 바
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    // 기본 도구들
                    ForEach([AnnotationTool.none, .pen, .highlight], id: \.self) { tool in
                        ToolButton(
                            tool: tool,
                            isSelected: selectedTool == tool,
                            color: tool == .pen ? selectedColor : tool.color
                        ) {
                            selectedTool = tool
                        }
                    }
                    
                    Divider()
                        .frame(height: 30)
                    
                    // 텍스트 추가
                    ActionToolButton(
                        icon: "textformat",
                        label: "텍스트",
                        color: .green,
                        isSelected: selectedTool == .text
                    ) {
                        onText()
                    }
                    
                    // 날짜 삽입
                    ActionToolButton(
                        icon: "calendar",
                        label: "날짜",
                        color: .orange,
                        isSelected: false
                    ) {
                        onDate()
                    }
                    
                    // 서명
                    ActionToolButton(
                        icon: "signature",
                        label: "서명",
                        color: .purple,
                        isSelected: selectedTool == .signature
                    ) {
                        onSignature()
                    }
                    
                    Divider()
                        .frame(height: 30)
                    
                    // 색상 설정
                    Button {
                        onColor()
                    } label: {
                        VStack(spacing: 4) {
                            ZStack {
                                Circle()
                                    .fill(selectedColor)
                                    .frame(width: 28, height: 28)
                                
                                Circle()
                                    .stroke(Color.primary.opacity(0.2), lineWidth: 2)
                                    .frame(width: 28, height: 28)
                            }
                            
                            Text("색상")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(.ultraThinMaterial)
        }
    }
}

// MARK: - Tool Button
struct ToolButton: View {
    let tool: AnnotationTool
    let isSelected: Bool
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: tool.icon)
                    .font(.title3)
                    .foregroundStyle(isSelected ? color : .secondary)
                    .frame(width: 44, height: 44)
                    .background(isSelected ? color.opacity(0.15) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                
                Text(tool.rawValue)
                    .font(.caption2)
                    .foregroundStyle(isSelected ? color : .secondary)
            }
        }
    }
}

// MARK: - Action Tool Button
struct ActionToolButton: View {
    let icon: String
    let label: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(isSelected ? color : .secondary)
                    .frame(width: 44, height: 44)
                    .background(isSelected ? color.opacity(0.15) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(isSelected ? color : .secondary)
            }
        }
    }
}

// MARK: - Expanded Toolbar (iPad)
struct ExpandedAnnotationToolbar: View {
    @Binding var selectedTool: AnnotationTool
    @Binding var selectedColor: Color
    @Binding var strokeWidth: CGFloat
    
    let onSignature: () -> Void
    let onText: () -> Void
    let onDate: () -> Void
    
    let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .black]
    
    var body: some View {
        VStack(spacing: 16) {
            // 도구 선택
            HStack(spacing: 12) {
                ForEach(AnnotationTool.allCases, id: \.self) { tool in
                    if tool != .text && tool != .signature {
                        ToolButton(
                            tool: tool,
                            isSelected: selectedTool == tool,
                            color: tool == .pen ? selectedColor : tool.color
                        ) {
                            selectedTool = tool
                        }
                    }
                }
            }
            
            Divider()
            
            // 빠른 액션
            HStack(spacing: 20) {
                Button {
                    onText()
                } label: {
                    Label("텍스트", systemImage: "textformat")
                }
                
                Button {
                    onDate()
                } label: {
                    Label("날짜", systemImage: "calendar")
                }
                
                Button {
                    onSignature()
                } label: {
                    Label("서명", systemImage: "signature")
                }
            }
            .font(.subheadline)
            
            Divider()
            
            // 색상 선택
            HStack(spacing: 12) {
                ForEach(colors, id: \.self) { color in
                    Circle()
                        .fill(color)
                        .frame(width: 30, height: 30)
                        .overlay(
                            Circle()
                                .stroke(Color.primary, lineWidth: selectedColor == color ? 2 : 0)
                        )
                        .onTapGesture {
                            selectedColor = color
                        }
                }
            }
            
            // 굵기 조절
            HStack {
                Image(systemName: "pencil.tip")
                    .font(.caption)
                Slider(value: $strokeWidth, in: 1...10, step: 1)
                Text("\(Int(strokeWidth))")
                    .font(.caption)
                    .monospacedDigit()
                    .frame(width: 20)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    VStack {
        Spacer()
        AnnotationToolbar(
            selectedTool: .constant(.pen),
            selectedColor: .constant(.red),
            strokeWidth: .constant(3),
            onSignature: {},
            onText: {},
            onDate: {},
            onColor: {}
        )
    }
}
