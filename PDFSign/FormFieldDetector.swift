//
//  FormFieldDetector.swift
//  PDFSign
//
//  PDF 폼 필드 자동 감지
//

import Foundation
import PDFKit
import Vision

class FormFieldDetector {
    
    // MARK: - Detect Form Fields
    static func detectFields(in document: PDFDocument) async -> [DetectedField] {
        var detectedFields: [DetectedField] = []
        
        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }
            
            // 기존 PDF 주석(폼 필드) 감지
            let existingFields = detectExistingFormFields(on: page, pageIndex: pageIndex)
            detectedFields.append(contentsOf: existingFields)
            
            // 빈 영역 감지 (밑줄, 박스 등)
            let image = page.thumbnail(of: CGSize(width: 1000, height: 1414), for: .mediaBox)
            let emptyAreas = await detectEmptyAreas(in: image, pageIndex: pageIndex, pageSize: page.bounds(for: .mediaBox).size)
            detectedFields.append(contentsOf: emptyAreas)
        }
        
        return detectedFields
    }
    
    // MARK: - Detect Existing Form Fields
    private static func detectExistingFormFields(on page: PDFPage, pageIndex: Int) -> [DetectedField] {
        var fields: [DetectedField] = []
        
        for annotation in page.annotations {
            guard let fieldType = mapAnnotationType(annotation) else { continue }
            
            let field = DetectedField(
                id: UUID(),
                type: fieldType,
                bounds: annotation.bounds,
                pageIndex: pageIndex,
                confidence: 1.0,
                suggestedLabel: annotation.fieldName ?? "필드"
            )
            
            fields.append(field)
        }
        
        return fields
    }
    
    private static func mapAnnotationType(_ annotation: PDFAnnotation) -> DetectedFieldType? {
        guard annotation.type == "Widget" else { return nil }

        let widgetType = annotation.widgetFieldType
        if widgetType == .text {
            return .textField
        } else if widgetType == .button {
            if annotation.buttonWidgetStateString == "Yes" || annotation.buttonWidgetStateString == "Off" {
                return .checkbox
            }
            return .signature
        } else if widgetType == .choice {
            return .dropdown
        } else if widgetType == .signature {
            return .signature
        } else {
            return .textField
        }
    }
    
    // MARK: - Detect Empty Areas (Vision)
    private static func detectEmptyAreas(in image: UIImage, pageIndex: Int, pageSize: CGSize) async -> [DetectedField] {
        guard let cgImage = image.cgImage else { return [] }
        
        return await withCheckedContinuation { continuation in
            var fields: [DetectedField] = []
            
            let request = VNDetectRectanglesRequest { request, error in
                guard error == nil,
                      let results = request.results as? [VNRectangleObservation] else {
                    continuation.resume(returning: [])
                    return
                }
                
                for observation in results {
                    // 작은 사각형만 필드로 인식 (전체 페이지 크기 대비)
                    let width = observation.boundingBox.width
                    let height = observation.boundingBox.height
                    
                    // 입력 필드 크기 범위 체크
                    if width > 0.1 && width < 0.8 && height > 0.01 && height < 0.1 {
                        let bounds = CGRect(
                            x: observation.boundingBox.origin.x * pageSize.width,
                            y: observation.boundingBox.origin.y * pageSize.height,
                            width: observation.boundingBox.width * pageSize.width,
                            height: observation.boundingBox.height * pageSize.height
                        )
                        
                        let field = DetectedField(
                            id: UUID(),
                            type: .textField,
                            bounds: bounds,
                            pageIndex: pageIndex,
                            confidence: Double(observation.confidence),
                            suggestedLabel: nil
                        )
                        
                        fields.append(field)
                    }
                }
                
                continuation.resume(returning: fields)
            }
            
            request.minimumAspectRatio = 0.1
            request.maximumAspectRatio = 10.0
            request.minimumSize = 0.05
            request.maximumObservations = 50
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: [])
            }
        }
    }
    
    // MARK: - Detect Signature Areas
    static func detectSignatureAreas(in document: PDFDocument) async -> [DetectedField] {
        var signatureFields: [DetectedField] = []
        
        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }
            
            // 텍스트에서 서명 관련 키워드 검색
            if let pageContent = page.string {
                let signatureKeywords = ["서명", "sign", "signature", "싸인", "날인", "印"]
                
                for keyword in signatureKeywords {
                    if let range = pageContent.range(of: keyword, options: .caseInsensitive) {
                        // 키워드 위치 근처에 서명 필드 추가
                        let selection = page.selection(for: NSRange(range, in: pageContent))
                        if let bounds = selection?.bounds(for: page) {
                            // 서명 영역은 키워드 옆/아래
                            let signatureBounds = CGRect(
                                x: bounds.maxX + 20,
                                y: bounds.minY - 10,
                                width: 150,
                                height: 50
                            )
                            
                            let field = DetectedField(
                                id: UUID(),
                                type: .signature,
                                bounds: signatureBounds,
                                pageIndex: pageIndex,
                                confidence: 0.8,
                                suggestedLabel: "서명"
                            )
                            
                            signatureFields.append(field)
                        }
                    }
                }
            }
        }
        
        return signatureFields
    }
    
    // MARK: - Detect Date Fields
    static func detectDateFields(in document: PDFDocument) async -> [DetectedField] {
        var dateFields: [DetectedField] = []
        
        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }
            
            if let pageContent = page.string {
                let dateKeywords = ["날짜", "date", "일자", "년", "월", "일", "작성일"]
                
                for keyword in dateKeywords {
                    if let range = pageContent.range(of: keyword, options: .caseInsensitive) {
                        let selection = page.selection(for: NSRange(range, in: pageContent))
                        if let bounds = selection?.bounds(for: page) {
                            let dateBounds = CGRect(
                                x: bounds.maxX + 10,
                                y: bounds.minY,
                                width: 100,
                                height: 20
                            )
                            
                            let field = DetectedField(
                                id: UUID(),
                                type: .date,
                                bounds: dateBounds,
                                pageIndex: pageIndex,
                                confidence: 0.7,
                                suggestedLabel: "날짜"
                            )
                            
                            dateFields.append(field)
                        }
                    }
                }
            }
        }
        
        return dateFields
    }
}

// MARK: - Detected Field Model
struct DetectedField: Identifiable {
    let id: UUID
    let type: DetectedFieldType
    let bounds: CGRect
    let pageIndex: Int
    let confidence: Double
    var suggestedLabel: String?
    var value: String = ""
    var isFilled: Bool = false
}

enum DetectedFieldType: String {
    case textField = "텍스트"
    case checkbox = "체크박스"
    case signature = "서명"
    case date = "날짜"
    case dropdown = "선택"
    case initial = "이니셜"
}

// MARK: - Form Field Navigator
class FormFieldNavigator: ObservableObject {
    @Published var fields: [DetectedField] = []
    @Published var currentFieldIndex: Int = 0
    @Published var isNavigating: Bool = false
    
    var currentField: DetectedField? {
        guard currentFieldIndex >= 0 && currentFieldIndex < fields.count else { return nil }
        return fields[currentFieldIndex]
    }
    
    var hasNextField: Bool {
        currentFieldIndex < fields.count - 1
    }
    
    var hasPreviousField: Bool {
        currentFieldIndex > 0
    }
    
    var unfilledCount: Int {
        fields.filter { !$0.isFilled }.count
    }
    
    func loadFields(from document: PDFDocument) async {
        let detected = await FormFieldDetector.detectFields(in: document)
        let signatures = await FormFieldDetector.detectSignatureAreas(in: document)
        let dates = await FormFieldDetector.detectDateFields(in: document)
        
        await MainActor.run {
            self.fields = detected + signatures + dates
            self.fields.sort { ($0.pageIndex, $0.bounds.minY) < ($1.pageIndex, $1.bounds.minY) }
            self.isNavigating = !self.fields.isEmpty
        }
    }
    
    func nextField() {
        guard hasNextField else { return }
        currentFieldIndex += 1
    }
    
    func previousField() {
        guard hasPreviousField else { return }
        currentFieldIndex -= 1
    }
    
    func goToField(at index: Int) {
        guard index >= 0 && index < fields.count else { return }
        currentFieldIndex = index
    }
    
    func markCurrentAsFilled() {
        guard currentFieldIndex < fields.count else { return }
        fields[currentFieldIndex].isFilled = true
    }
}
