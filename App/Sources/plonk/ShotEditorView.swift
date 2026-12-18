import SwiftUI

// Screenshot annotation editor: pick a shape, colour and width, draw over the
// capture, then copy or save the flattened result.

struct ShotEditorView: View {
    @ObservedObject var model: AppModel
    let image: NSImage
    private let mosaicSource: ShotMosaicSource?
    private let scrollable: Bool
    let defaultFolder: String
    let onFinish: (_ copied: Bool, _ savedPath: String?) -> Void
    private let onRepin: ((AnnotationHistory) -> Bool)?

    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var annotation: ShotAnnotationState
    @StateObject private var marks: ShotMarkup
    @State private var status: String?

    static let minimumSize = CGSize(width: 780, height: 520)
    private static let titleHeight: CGFloat = 32
    private static let toolbarHeight: CGFloat = 48
    private static let footerHeight: CGFloat = 40
    private static let sideInset: CGFloat = 16
    private static let canvasInset: CGFloat = 40

    static func initialSize(for image: CGSize) -> CGSize {
        CGSize(width: (image.width + 2 * sideInset).clamped(to: 800...1400),
               height: (image.height + titleHeight + toolbarHeight + footerHeight + 2 * canvasInset).clamped(to: 600...900))
    }

    init(model: AppModel, image: NSImage, history: AnnotationHistory, annotation: ShotAnnotationState?,
         mosaicSource: ShotMosaicSource? = nil, textDraft: ShotTextDraft? = nil, scrollable: Bool = false,
         defaultFolder: String,
         onRepin: ((AnnotationHistory) -> Bool)? = nil, onFinish: @escaping (Bool, String?) -> Void) {
        self.model = model
        self.image = image
        self.mosaicSource = mosaicSource ?? ShotBitmap(capture: image).map { ShotMosaicSource(bitmap: $0) }
        self.scrollable = scrollable
        self.defaultFolder = defaultFolder
        self.onFinish = onFinish
        self.onRepin = onRepin
        let annotation = annotation ?? ShotAnnotationState(defaults: model.config.shotAnnotationStyles)
        annotation.enterEditor()
        self.annotation = annotation
        _marks = StateObject(wrappedValue: ShotMarkup(history: history, textDraft: textDraft))
    }

    var body: some View {
        VStack(spacing: 0) {
            titleBar
            toolbar
                .zIndex(1)
            canvas
                .padding(.horizontal, Self.sideInset)
                .padding(.vertical, Self.canvasInset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Ink.shotEditorCanvas(scheme))
            footer
        }
        .frame(minWidth: Self.minimumSize.width, minHeight: Self.minimumSize.height)
        .background(Ink.shotEditorSurface(scheme))
        .ignoresSafeArea(.container, edges: .top)
        .tint(accent)
        .accentColor(accent)
    }

    private var accent: Color {
        Color(nsColor: model.config.appearance.accent)
    }

    private var titleBar: some View {
        Text(.windowScreenshot)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.secondary)
            .padding(.leading, 88)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: Self.titleHeight)
            .accessibilityHidden(true)
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(Annotation.Kind.toolbarOrder) { choice in
                    let active = choice == annotation.tool
                    Button {
                        if !active {
                            marks.history.finishHighlightStyleEditing()
                            marks.selectTool(choice, in: annotation)
                            marks.input.restoreFocus()
                        }
                    } label: {
                        Group {
                            if choice == .stepNumber {
                                StepToolIcon(number: marks.history.nextStepNumber)
                            } else {
                                ShotIconView(image: ShotIcons.annotations[choice], fallback: choice.editorSymbol)
                            }
                        }
                        .foregroundStyle(active ? accent : .primary.opacity(0.9))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(choice == .mosaic && mosaicSource == nil)
                    .accessibilityLabel(Text(choice.title))
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .help(String(localized: choice.title))
                }
            }
            .background(Ink.shotEditorTools(scheme), in: RoundedRectangle(cornerRadius: 4))
            .fixedSize()

            if annotation.tool == .text {
                AnnotationTextControls(style: marks.textStyle(annotation), onSelectColor: marks.input.restoreFocus) { editing in
                    marks.sizeEditingChanged(editing)
                    if !editing { marks.input.restoreFocus() }
                }
            } else if annotation.tool == .stepNumber {
                AnnotationPalette(selection: marks.stepColor(annotation), compact: true, paint: StepBadge.paint) {
                    marks.finishText()
                    marks.input.restoreFocus()
                }
                AnnotationSizeSlider(value: marks.stepDiameter(annotation), kind: .stepNumber) { editing in
                    marks.sizeEditingChanged(editing)
                    if !editing { marks.input.restoreFocus() }
                }
            } else if annotation.tool == .mosaic {
                AnnotationSizeSlider(value: $annotation.styles.mosaicBlockSize, kind: .mosaic)
            } else if let kind = annotation.tool, let path = AnnotationStyles.path(for: kind) {
                let style = Binding(get: { annotation.styles[keyPath: path] }, set: { value in
                    annotation.styles[keyPath: path] = value
                    if kind == .regionHighlight {
                        marks.history.applyRegionHighlightStyle(value, pixelWidth: imagePixelSize.width)
                    }
                })
                AnnotationPalette(selection: style.color, compact: true)
                AnnotationSizeSlider(value: style.width, kind: kind)
            }

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                historyButton(redo: false)
                historyButton(redo: true)
                repinButton
            }
        }
        .padding(.horizontal, Self.sideInset)
        .frame(height: Self.toolbarHeight)
    }

    @ViewBuilder
    private var repinButton: some View {
        if let onRepin {
            Button {
                marks.finishText()
                if !onRepin(marks.history) { status = String(localized: .shotCaptureFailed) }
            } label: {
                ShotIconView(image: ShotIcons.pin, fallback: "pin.fill")
                    .frame(width: 24)
            }
            .buttonStyle(ShotEditorButtonStyle())
            .accessibilityLabel(Text(.shotPinAgain))
            .help(String(localized: .shotPinAgain))
        }
    }

    private func historyButton(redo: Bool) -> some View {
        let title: LocalizedStringResource = redo ? .shotEditorRedo : .shotEditorUndo
        return Button {
            marks.stepHistory(redo: redo)
            marks.input.restoreFocus()
        } label: {
            ShotIconView(image: redo ? ShotIcons.redo : ShotIcons.undo,
                         fallback: redo ? "arrow.uturn.forward" : "arrow.uturn.backward")
                .frame(width: 24)
        }
        .buttonStyle(ShotEditorButtonStyle())
        .keyboardShortcut("z", modifiers: redo ? [.command, .shift] : .command)
        .disabled(redo ? !marks.canRedo : !marks.canUndo)
        .accessibilityLabel(Text(title))
        .help(String(localized: title))
    }

    private var canvas: some View {
        GeometryReader { geo in
            if scrollable {
                let width = min(geo.size.width, imagePixelSize.width)
                let size = CGSize(width: width, height: imagePixelSize.height * width / imagePixelSize.width)
                ScrollView(.vertical) {
                    canvasImage(in: size)
                        .frame(maxWidth: .infinity)
                }
            } else {
                canvasImage(in: geo.size)
            }
        }
    }

    private func canvasImage(in size: CGSize) -> some View {
        let viewport = mosaicSource?.viewport
        let imageSize = imagePixelSize
        let fitted = ImageFit.rect(for: imageSize, in: size)
        return AnnotatedImage(image: image, annotations: marks.visibleMarks, live: marks.history.live,
                              selectedMark: marks.selectedMark, pixelViewport: viewport, mosaicSource: mosaicSource)
            .frame(width: size.width, height: size.height)
            .overlay {
                ShotEditorDragInput(
                    imageFrame: fitted,
                    minimumDragDistance: annotation.tool == .mosaic || annotation.tool?.drawsLineSegment == true
                        ? 0 : 1,
                    marks: marks, annotation: annotation, captureWidth: image.size.width, pixelViewport: viewport
                ) { point in
                    annotation.beginMark(in: &marks.history, at: ImageFit.unitPoint(point, in: fitted),
                                         viewWidth: fitted.width, pixelWidth: imageSize.width)
                } onDrag: { point, shift in
                    marks.history.drag(to: ImageFit.unitPoint(point, in: fitted), constrainedIn: shift ? imageSize : nil)
                } onEnd: { point, shift in
                    marks.history.end(at: ImageFit.unitPoint(point, in: fitted), constrainedIn: shift ? imageSize : nil,
                                      mosaicSource: mosaicSource)
                } onShiftChange: { shift in
                    marks.history.updateShiftConstraint(in: shift ? imageSize : nil)
                } onCancel: {
                    marks.history.cancel()
                } onCopy: {
                    copy()
                }
                .frame(width: size.width, height: size.height)
            }
    }

    private var imagePixelSize: CGSize {
        mosaicSource?.viewport.size ?? image.size
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if let status {
                Text(status).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            outputButton(.shotEditorSaveAs, action: saveAs)
            outputButton(.shotEditorSaveToFolder) { save(to: .folder(defaultFolder)) }
            outputButton(.shotEditorCopy, prominent: true, action: copy)
                .keyboardShortcut(annotation.tool == .text || annotation.tool == .stepNumber ? nil : .defaultAction)
        }
        .padding(.horizontal, Self.sideInset)
        .frame(height: Self.footerHeight)
    }

    private func outputButton(_ title: LocalizedStringResource, prominent: Bool = false,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 12)
        }
        .buttonStyle(ShotEditorButtonStyle(prominent: prominent))
    }

    // MARK: - Output

    private func copy() {
        guard let output = rendered() else {
            status = String(localized: .shotEditorRenderFailed)
            return
        }
        guard ScreenshotManager.copyToClipboard(output) else {
            status = String(localized: .shotCopyFailed)
            return
        }
        onFinish(true, nil)
    }

    private func save(to destination: ScreenshotManager.Destination) {
        guard let output = rendered() else {
            status = String(localized: .shotEditorRenderFailed)
            return
        }
        guard let path = ScreenshotManager.save(output, to: destination) else {
            status = String(localized: .shotEditorWriteFailed)
            return
        }
        onFinish(false, path)
    }

    private func rendered() -> NSImage? {
        marks.finishText()
        return image.annotated(with: marks.history.annotations, pixelViewport: mosaicSource?.viewport)
    }

    private func saveAs() {
        marks.finishText()
        let panel = ShotSavePanel.make(in: defaultFolder)
        let completion: (NSApplication.ModalResponse) -> Void = { response in
            if response == .OK, let url = panel.url { save(to: .path(url.path)) }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: completion)
        } else {
            panel.begin(completionHandler: completion)
        }
    }
}
