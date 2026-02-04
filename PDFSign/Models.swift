//
//  Models.swift
//  PDFSign
//
//  데이터 모델 정의
//

import Foundation
import SwiftUI
import UIKit

// MARK: - PDF File Item
struct PDFFileItem: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let url: URL
    let dateAdded: Date
    let fileSize: Int64
    var isModified: Bool = false
    
    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
    
    var formattedDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: dateAdded, relativeTo: Date())
    }
    
    static func == (lhs: PDFFileItem, rhs: PDFFileItem) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Signature Item
struct SignatureItem: Identifiable, Codable {
    var id: UUID
    var name: String
    var imageData: Data
    var dateCreated: Date
    
    var image: UIImage? {
        UIImage(data: imageData)
    }
}

// MARK: - Annotation Item
struct AnnotationItem: Identifiable, Codable {
    let id: UUID
    let type: AnnotationType
    let pageIndex: Int
    let bounds: CGRect
    let content: String?
    let color: CodableColor
    let createdAt: Date
    
    enum AnnotationType: String, Codable {
        case signature
        case text
        case highlight
        case underline
        case strikethrough
        case freehand
        case stamp
    }
}

// MARK: - Codable Color
struct CodableColor: Codable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double
    
    init(color: Color) {
        let uiColor = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.red = Double(r)
        self.green = Double(g)
        self.blue = Double(b)
        self.alpha = Double(a)
    }
    
    var color: Color {
        Color(red: red, green: green, blue: blue, opacity: alpha)
    }
    
    var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: alpha)
    }
}

// MARK: - Form Field
struct FormField: Identifiable {
    let id: UUID
    let type: FormFieldType
    let bounds: CGRect
    let pageIndex: Int
    var value: String
    var isRequired: Bool
    
    enum FormFieldType {
        case text
        case checkbox
        case radio
        case signature
        case date
        case dropdown
    }
}

// MARK: - PDF Template
struct PDFTemplate: Identifiable, Codable {
    let id: UUID
    let name: String
    let description: String
    let category: TemplateCategory
    let thumbnailData: Data?
    let fileData: Data
    
    enum TemplateCategory: String, Codable, CaseIterable {
        case contract = "계약서"
        case invoice = "청구서"
        case nda = "비밀유지계약"
        case resume = "이력서"
        case other = "기타"
    }
}

// MARK: - Recent Action
struct RecentAction: Identifiable {
    let id: UUID
    let type: ActionType
    let fileName: String
    let timestamp: Date
    
    enum ActionType: String {
        case opened = "열람"
        case signed = "서명"
        case annotated = "주석"
        case merged = "병합"
        case split = "분할"
        case shared = "공유"
    }
}

// MARK: - Export Options
struct ExportOptions {
    var quality: ExportQuality
    var includeAnnotations: Bool
    var flattenAnnotations: Bool
    var password: String?
    
    enum ExportQuality: String, CaseIterable {
        case original = "원본"
        case high = "고화질"
        case medium = "중간"
        case low = "저화질"
        
        var compressionQuality: CGFloat {
            switch self {
            case .original: return 1.0
            case .high: return 0.9
            case .medium: return 0.7
            case .low: return 0.5
            }
        }
    }
    
    static let `default` = ExportOptions(
        quality: .original,
        includeAnnotations: true,
        flattenAnnotations: false,
        password: nil
    )
}

// MARK: - App Settings
struct AppSettings: Codable {
    var defaultTool: String
    var defaultColor: CodableColor
    var defaultStrokeWidth: Double
    var autoSave: Bool
    var showPageNumbers: Bool
    var darkModePreference: DarkModePreference
    
    enum DarkModePreference: String, Codable, CaseIterable {
        case system = "시스템"
        case light = "라이트"
        case dark = "다크"
    }
    
    static let `default` = AppSettings(
        defaultTool: "none",
        defaultColor: CodableColor(color: .red),
        defaultStrokeWidth: 3.0,
        autoSave: true,
        showPageNumbers: true,
        darkModePreference: .system
    )
}

