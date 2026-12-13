import SwiftUI

// Screenshot annotation editor: pick a shape, colour and width, draw over the
// capture, then copy or save the flattened result.

struct ShotEditorView: View {
    @ObservedObject var model: AppModel
    let image: NSImage
    private let mosaicSource: ShotMosaicSource?
    let defaultFolder: String
    let onFinish: (_ copied: Bool, _ savedPath: String?) -> Void
    private let onRepin: ((AnnotationHistory) -> Bool)?

    @ObservedObject private var annotation: ShotAnnotationState
    @StateObject private var marks: ShotMarkup
    @State private var status: String?

    init(model: AppModel, image: NSImage, history: AnnotationHistory, annotation: ShotAnnotationState?,
         mosaicSource: ShotMosaicSource? = nil, textDraft: ShotTextDraft? = nil, defaultFolder: String,
         onRepin: ((AnnotationHistory) -> Bool)? = nil, onFinish: @escaping (Bool, String?) -> Void) {
        self.model = model
        self.image = image
        self.mosaicSource = mosaicSource ?? ShotBitmap(capture: image).map { ShotMosaicSource(bitmap: $0) }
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
            toolbar
                .zIndex(1)
            Divider()
            canvas
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.06))
            Divider()
            footer
        }
        .frame(minWidth: 700, minHeight: 520)
    }

    private var toolbar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 0) {
                ForEach(Annotation.Kind.allCases) { choice in
                    let active = choice == annotation.tool
                    Button {
                        if !active {
                            marks.history.finishHighlightStyleEditing()
                            marks.selectTool(choice, in: annotation)
                            marks.input.restoreFocus()
                        }
                    } label: {
                        Group {
                            if choice == .text {
                                Text(.annotationTextGlyph).font(.system(size: 15, weight: .medium))
                            } else if choice == .stepNumber {
                                StepToolIcon(number: marks.history.nextStepNumber)
                            } else {
                                Image(systemName: choice.editorSymbol)
                            }
                        }
                        .foregroundStyle(active ? Color(nsColor: model.config.appearance.accent) : .primary)
                        .frame(width: 30, height: 24)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(choice == .mosaic && mosaicSource == nil)
                    .accessibilityLabel(Text(choice.title))
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .help(String(localized: choice.title))
                }
            }
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
            .fixedSize()

            if annotation.tool == .text {
                AnnotationTextControls(style: marks.textStyle(annotation), onSelectColor: marks.input.restoreFocus) { editing in
                    marks.sizeEditingChanged(editing)
                    if !editing { marks.input.restoreFocus() }
                }
            } else if annotation.tool == .stepNumber {
                AnnotationPalette(selection: marks.stepColor(annotation), paint: StepBadge.paint) {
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
                AnnotationPalette(selection: style.color)
                AnnotationSizeSlider(value: style.width, kind: kind)
            }

            Spacer()

            if let onRepin {
                Button {
                    marks.finishText()
                    if !onRepin(marks.history) { status = String(localized: .shotCaptureFailed) }
                } label: {
                    if let pin = PinnedShotIcons.pin {
                        Image(nsImage: pin)
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 18, height: 18)
                    } else {
                        Image(systemName: "pin.fill")
                    }
                }
                .accessibilityLabel(Text(.shotPinAgain))
                .help(String(localized: .shotPinAgain))
            }

            Button {
                marks.stepHistory(redo: false)
                marks.input.restoreFocus()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .keyboardShortcut("z", modifiers: .command)
            .disabled(!marks.canUndo)
            .help(String(localized: .shotEditorUndo))

            Button {
                marks.stepHistory(redo: true)
                marks.input.restoreFocus()
            } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .keyboardShortcut("z", modifiers: [.command, .shift])
            .disabled(!marks.canRedo)
            .help(String(localized: .shotEditorRedo))
        }
        .padding(10)
    }

    private var canvas: some View {
        GeometryReader { geo in
            // The image is aspect-fitted inside the pane, so gesture points get
            // mapped against that rect and not the pane.
            let viewport = mosaicSource?.viewport
            let imageSize = imagePixelSize
            let fitted = ImageFit.rect(for: imageSize, in: geo.size)
            AnnotatedImage(image: image, annotations: marks.visibleMarks, live: marks.history.live, selectedMark: marks.selectedMark,
                           pixelViewport: viewport, mosaicSource: mosaicSource)
                .frame(width: geo.size.width, height: geo.size.height)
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
                    .frame(width: geo.size.width, height: geo.size.height)
                }
        }
    }

    private var imagePixelSize: CGSize {
        mosaicSource?.viewport.size ?? image.size
    }

    private var footer: some View {
        HStack {
            if let status {
                Text(status).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button(String(localized: .shotEditorSaveAs), action: saveAs)
            Button(String(localized: .shotEditorSaveToFolder)) { save(to: .folder(defaultFolder)) }
            Button(String(localized: .shotEditorCopy), action: copy)
                .keyboardShortcut(annotation.tool == .text || annotation.tool == .stepNumber ? nil : .defaultAction)
        }
        .padding(10)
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
