import SwiftUI
import AVFoundation
import PhotosUI

// MARK: Camera

nonisolated final class FoodCamera: NSObject, AVCapturePhotoCaptureDelegate, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let metaOutput = AVCaptureMetadataOutput()
    private let queue = DispatchQueue(label: "him75.camera")
    private var configured = false
    var onPhoto: (@Sendable (UIImage) -> Void)?
    var onCode: (@Sendable (String) -> Void)?
    private var scanning = false

    func start(available: @escaping @Sendable (Bool) -> Void) {
        queue.async {
            if !self.configured {
                self.session.beginConfiguration()
                self.session.sessionPreset = .photo
                var types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera]
                if #available(iOS 17.0, *) { types.append(.external) }
                let discovery = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .unspecified)
                let device = discovery.devices.first(where: { $0.position == .back }) ?? discovery.devices.first
                guard let device, let input = try? AVCaptureDeviceInput(device: device), self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    available(false)
                    return
                }
                self.session.addInput(input)
                if self.session.canAddOutput(self.photoOutput) { self.session.addOutput(self.photoOutput) }
                if self.session.canAddOutput(self.metaOutput) {
                    self.session.addOutput(self.metaOutput)
                    self.metaOutput.setMetadataObjectsDelegate(self, queue: self.queue)
                    let want: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce, .code128]
                    self.metaOutput.metadataObjectTypes = want.filter { self.metaOutput.availableMetadataObjectTypes.contains($0) }
                }
                self.session.commitConfiguration()
                self.configured = true
            }
            if !self.session.isRunning { self.session.startRunning() }
            available(true)
        }
    }

    func stop() { queue.async { if self.session.isRunning { self.session.stopRunning() } } }

    func setBarcodeMode(_ on: Bool) { queue.async { self.scanning = on } }

    func capture() {
        queue.async {
            let settings = AVCapturePhotoSettings()
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard let data = photo.fileDataRepresentation(), let img = UIImage(data: data) else { return }
        onPhoto?(img)
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard scanning, let code = (objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
        scanning = false
        onCode?(code)
    }
}

private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    final class V: UIView { override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self } }
    func makeUIView(context: Context) -> V {
        let v = V()
        (v.layer as? AVCaptureVideoPreviewLayer)?.session = session
        (v.layer as? AVCaptureVideoPreviewLayer)?.videoGravity = .resizeAspectFill
        return v
    }
    func updateUIView(_ uiView: V, context: Context) {}
}

// MARK: Scan screen

private enum ScanStage: Equatable {
    case camera
    case analyzing
    case failed(String)
}

struct FoodScanView: View {
    init(startBarcode: Bool = false) { _barcodeMode = State(initialValue: startBarcode) }
    @Environment(\.dismiss) private var dismiss
    @Environment(FoodStore.self) private var foods
    @State private var camera = FoodCamera()
    @State private var hasCamera = true
    @State private var denied = false
    @State private var barcodeMode = false
    @State private var stage: ScanStage = .camera
    @State private var photo: UIImage?
    @State private var result: ScanResult?
    @State private var picker: PhotosPickerItem?
    @State private var flash = false
    @State private var describing = false
    @State private var describeText = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if hasCamera && !denied {
                CameraPreview(session: camera.session).ignoresSafeArea()
            } else {
                VStack(spacing: 10) {
                    Image(systemName: denied ? "camera.badge.ellipsis" : "camera").font(.serif(34)).foregroundStyle(Theme.muted)
                    Text(denied ? "Camera access is off" : "No camera here").font(.serif(20)).foregroundStyle(Theme.ink)
                    Text(denied ? "Allow it in Settings, or pick a photo." : "Pick a photo of your meal instead.")
                        .font(.serif(14, italic: true)).foregroundStyle(Theme.muted)
                    if denied {
                        Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
                            .font(.serif(15, weight: .medium)).foregroundStyle(Theme.ink).padding(.top, 4)
                    }
                }
            }

            // Frame guides: solid white corners, bigger for food
            CornerFrame(corner: 34)
                .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                .frame(width: barcodeMode ? 300 : 340, height: barcodeMode ? 170 : 400)
                .allowsHitTesting(false)
                .opacity(stage == .camera ? 1 : 0)
                .animation(.spring(duration: 0.35), value: barcodeMode)

            VStack {
                ZStack {
                    Text("75 Him").font(.serif(14, weight: .medium)).foregroundStyle(.white.opacity(0.9))
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.serif(15, weight: .bold)).foregroundStyle(.white)
                                .frame(width: 42, height: 42).background(Circle().fill(.black.opacity(0.5)))
                        }
                        Spacer()
                    }
                }
                .padding(.horizontal, 20).padding(.top, 8)
                Spacer()
                if stage == .camera {
                    VStack(spacing: 22) {
                        Text(barcodeMode ? "point at a barcode" : "fit your meal in the frame")
                            .font(.serif(15, italic: true)).foregroundStyle(.white.opacity(0.85))
                        HStack {
                            PhotosPicker(selection: $picker, matching: .images) {
                                Image(systemName: "photo").font(.serif(20)).foregroundStyle(.white)
                                    .frame(width: 56, height: 56).background(Circle().fill(.white.opacity(0.16)))
                            }
                            .opacity(barcodeMode ? 0 : 1).disabled(barcodeMode)
                            Spacer()
                            if !barcodeMode {
                                Button { shoot() } label: {
                                    ZStack {
                                        Circle().stroke(.white, lineWidth: 4).frame(width: 78, height: 78)
                                        Circle().fill(.white).frame(width: 62, height: 62)
                                    }
                                }
                                .buttonStyle(PressableStyle())
                                .opacity(!hasCamera ? 0.25 : 1)
                                .disabled(!hasCamera || denied)
                            }
                            Spacer()
                            Color.clear.frame(width: 56, height: 56)
                        }
                        .padding(.horizontal, 36)
                    }
                    .padding(.bottom, 36)
                }
            }

            if flash { Color.white.ignoresSafeArea().transition(.opacity).allowsHitTesting(false) }

            if stage != .camera { overlay }
        }
        .onAppear { setup() }
        .onDisappear { camera.stop() }
        .onChange(of: picker) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self), let ui = UIImage(data: data) { analyze(ui) }
            }
        }
        .fullScreenCover(item: Binding(get: { result.map { ReviewBox(result: $0) } }, set: { if $0 == nil { result = nil } })) { box in
            FoodReviewView(result: box.result, photo: photo) { dismiss() }
        }
    }

    @ViewBuilder private var overlay: some View {
        ZStack {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill().ignoresSafeArea().blur(radius: 24).overlay(Color.black.opacity(0.55))
            } else { Color.black.opacity(0.8).ignoresSafeArea() }
            VStack(spacing: 18) {
                if let photo {
                    Image(uiImage: photo).resizable().scaledToFill().frame(width: 220, height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                }
                switch stage {
                case .analyzing:
                    ProgressView().tint(.white)
                    Text("reading your meal").font(.serif(20)).foregroundStyle(.white)
                    Text("finding every item and its weight").font(.serif(14, italic: true)).foregroundStyle(.white.opacity(0.6))
                case .failed(let msg):
                    Text(msg).font(.serif(18)).foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal, 30)
                    Button { stage = .camera; photo = nil; describing = false } label: {
                        Text("try again").font(.serif(16, weight: .medium)).foregroundStyle(Theme.onInk)
                            .padding(.horizontal, 28).frame(height: 46).background(Capsule().fill(Theme.ink))
                    }
                    .buttonStyle(PressableStyle())
                    if describing {
                        HStack(spacing: 8) {
                            TextField("e.g. 2 eggs, toast with butter", text: $describeText, axis: .vertical)
                                .font(.serif(15)).foregroundStyle(.white).lineLimit(1...3)
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .background(Capsule().fill(.white.opacity(0.16)))
                            Button { describe() } label: {
                                Image(systemName: "arrow.up").font(.serif(15, weight: .bold)).foregroundStyle(Theme.onInk)
                                    .frame(width: 44, height: 44).background(Circle().fill(Theme.ink))
                                    .opacity(describeText.trimmingCharacters(in: .whitespaces).isEmpty ? 0.35 : 1)
                            }
                            .disabled(describeText.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                        .padding(.horizontal, 24)
                    } else {
                        Button { withAnimation { describing = true } } label: {
                            Text("or type what you ate").font(.serif(15, italic: true)).foregroundStyle(.white.opacity(0.75))
                        }
                    }
                default: EmptyView()
                }
            }
        }
        .transition(.opacity)
    }

    private func modePill(_ t: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button { Haptics.select(); action() } label: {
            Text(t).font(.serif(15, weight: .medium)).foregroundStyle(on ? Theme.onInk : .white)
                .padding(.horizontal, 18).frame(height: 36)
                .background(Capsule().fill(on ? Theme.ink : .white.opacity(0.16)))
        }
        .buttonStyle(PressableStyle())
    }

    private func setup() {
        camera.setBarcodeMode(barcodeMode)
        camera.onPhoto = { img in Task { @MainActor in analyze(img) } }
        camera.onCode = { code in Task { @MainActor in lookupBarcode(code) } }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: denied = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                Task { @MainActor in
                    denied = !ok
                    if ok { startCamera() }
                }
            }
        default: startCamera()
        }
    }

    private func startCamera() {
        camera.start { ok in Task { @MainActor in hasCamera = ok } }
    }

    private func shoot() {
        Haptics.tap()
        withAnimation(.easeOut(duration: 0.08)) { flash = true }
        Task { try? await Task.sleep(for: .milliseconds(120)); withAnimation(.easeIn(duration: 0.2)) { flash = false } }
        camera.capture()
    }

    private func analyze(_ image: UIImage) {
        photo = image
        withAnimation { stage = .analyzing }
        Task {
            do {
                let r = try await FoodService.analyze(image: image, text: nil)
                Haptics.success()
                result = r
                stage = .camera
            } catch {
                stage = .failed(error.localizedDescription)
            }
        }
    }

    private func describe() {
        let text = describeText
        photo = nil
        withAnimation { stage = .analyzing }
        Task {
            do {
                let r = try await FoodService.analyze(image: nil, text: text)
                Haptics.success()
                result = r
                stage = .camera
                describing = false; describeText = ""
            } catch { stage = .failed(error.localizedDescription) }
        }
    }

    private func lookupBarcode(_ code: String) {
        Haptics.success()
        photo = nil
        withAnimation { stage = .analyzing }
        Task {
            if let p = await FoodService.barcode(code) {
                var note = "Straight from the product label (Open Food Facts)."
                if let s = p.servingLabel, p.servingGrams != nil { note += " Logged as one serving: \(s)." }
                if p.kcal100 > 40 && p.protein100 + p.carbs100 + p.fat100 == 0 { note = "This product's entry has calories but no macros. Check the label." }
                result = ScanResult(title: p.name, items: [p.item()], notes: note)
                stage = .camera
            } else {
                stage = .failed("That barcode isn't in the database. Scan the food itself, or type what it is.")
                camera.setBarcodeMode(false); barcodeMode = false
            }
        }
    }
}

private struct ReviewBox: Identifiable { let id = UUID(); let result: ScanResult }

// MARK: Review and log

struct FoodReviewView: View {
    let result: ScanResult
    var photo: UIImage?
    var onLogged: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(FoodStore.self) private var foods
    @State private var title = ""
    @State private var items: [FoodItem] = []
    @State private var hint = ""
    @State private var busy = false
    @State private var error: String?
    @State private var questions: [ScanQuestion] = []

    private var allLabel: Bool { !items.isEmpty && items.allSatisfy { $0.isLabel } }
    private var lowCount: Int { items.filter { $0.confidence == "low" }.count }
    /// Typical error band: none for label data, wider when the model is unsure.
    private var band: Double { allLabel ? 0 : (lowCount > 0 ? 0.25 : 0.15) }

    private var total: Int { items.reduce(0) { $0 + $1.kcal } }
    private var protein: Double { items.reduce(0) { $0 + $1.protein } }
    private var carbs: Double { items.reduce(0) { $0 + $1.carbs } }
    private var fat: Double { items.reduce(0) { $0 + $1.fat } }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.canvas.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left").font(.serif(16, weight: .semibold)).foregroundStyle(Theme.ink)
                                .frame(width: 42, height: 42).background(Circle().fill(Theme.card))
                        }
                        Spacer()
                    }
                    if let photo {
                        Image(uiImage: photo).resizable().scaledToFill().frame(height: 200).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                    TextField("Meal name", text: $title).font(.serif(26)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)

                    VStack(spacing: 4) {
                        Text("\(total)").font(.serif(64, weight: .ultraLight)).foregroundStyle(Theme.ink).contentTransition(.numericText(value: Double(total)))
                        Text("calories").font(.serif(15, italic: true)).foregroundStyle(Theme.muted)
                        if band > 0 {
                            Text("likely \(Int(Double(total) * (1 - band) / 5) * 5) to \(Int((Double(total) * (1 + band) / 5).rounded()) * 5)")
                                .font(.serif(13)).foregroundStyle(Theme.muted)
                        }
                        HStack(spacing: 6) {
                            Image(systemName: allLabel ? "checkmark.seal.fill" : "sparkles").font(.system(size: 12))
                            Text(allLabel ? "From the label" : "AI estimate: check the weights").font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(allLabel ? Color(red: 0.2, green: 0.6, blue: 0.35) : Theme.muted)
                        .padding(.horizontal, 12).frame(height: 28)
                        .background(Capsule().fill(Theme.card))
                        .padding(.top, 6)
                    }
                    HStack(spacing: 0) {
                        macro("protein", protein); macro("carbs", carbs); macro("fat", fat)
                    }

                    VStack(spacing: 0) {
                        ForEach($items) { $item in
                            ItemRow(item: $item) { withAnimation { items.removeAll { $0.id == item.id } } }
                            Rectangle().fill(Theme.hairline).frame(height: 0.5)
                        }
                    }

                    if !result.notes.isEmpty {
                        Text(result.notes).font(.serif(13, italic: true)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    }

                    ForEach(questions) { q in
                        VStack(spacing: 10) {
                            Text(q.question).font(.serif(16)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                            HStack(spacing: 8) {
                                ForEach(q.options, id: \.self) { opt in
                                    Button {
                                        Haptics.select()
                                        withAnimation { questions.removeAll { $0.id == q.id } }
                                        refine(with: "\(q.question) \(opt)")
                                    } label: {
                                        Text(opt).font(.serif(14, weight: .medium)).foregroundStyle(Theme.ink)
                                            .padding(.horizontal, 14).frame(height: 36)
                                            .background(Capsule().fill(Theme.card))
                                            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.5))
                                    }
                                    .buttonStyle(PressableStyle())
                                }
                            }
                        }
                        .padding(.vertical, 6)
                        .disabled(busy)
                    }

                    // Correct with words, the AI re-estimates.
                    HStack(spacing: 10) {
                        TextField("fix something? e.g. 2 eggs, no oil", text: $hint, axis: .vertical)
                            .font(.serif(15)).foregroundStyle(Theme.ink).lineLimit(1...3)
                            .padding(.horizontal, 16).padding(.vertical, 12).background(Capsule().fill(Theme.card))
                        Button { refine() } label: {
                            Group { if busy { ProgressView().tint(Theme.onInk) } else { Image(systemName: "arrow.clockwise") } }
                                .font(.serif(15, weight: .bold)).foregroundStyle(Theme.onInk)
                                .frame(width: 44, height: 44).background(Circle().fill(Theme.ink))
                                .opacity(hint.trimmingCharacters(in: .whitespaces).isEmpty ? 0.35 : 1)
                        }
                        .disabled(hint.trimmingCharacters(in: .whitespaces).isEmpty || busy)
                    }
                    if let error { Text(error).font(.serif(13)).foregroundStyle(.red.opacity(0.85)) }
                    Color.clear.frame(height: 90)
                }
                .padding(.horizontal, 20).padding(.top, 8)
            }
            .scrollDismissesKeyboard(.interactively)

            Button {
                guard !items.isEmpty else { return }
                foods.add(FoodEntry(title: title.isEmpty ? "Meal" : title, items: items), photo: photo)
                Haptics.success()
                dismiss(); onLogged()
            } label: { Text("Log meal") }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 24).padding(.bottom, 16)
            .opacity(items.isEmpty ? 0.4 : 1)
        }
        .onAppear { title = result.title; items = result.items; questions = result.questions }
    }

    private func macro(_ n: String, _ v: Double) -> some View {
        VStack(spacing: 3) {
            Text("\(Int(v.rounded()))g").font(.serif(22)).foregroundStyle(Theme.ink)
            Text(n).font(.serif(13, italic: true)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func refine(with answer: String? = nil) {
        busy = true; error = nil
        let summary = items.map { "\($0.name) \(Int($0.grams))g" }.joined(separator: ", ")
        let text = "Current estimate: \(summary). Correction: \(answer ?? hint). Keep every item the user did not mention exactly as estimated."
        Task {
            do {
                let r = try await FoodService.analyze(image: photo, text: text)
                withAnimation {
                    items = r.items; if !r.title.isEmpty { title = r.title }
                    if answer == nil { questions = [] }
                }
                if answer == nil { hint = "" }
                Haptics.success()
            } catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}

private struct ItemRow: View {
    @Binding var item: FoodItem
    var remove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if item.isLabel {
                        Image(systemName: "checkmark.seal.fill").font(.system(size: 11)).foregroundStyle(Color(red: 0.2, green: 0.6, blue: 0.35))
                    } else if let c = item.confidence {
                        Circle().fill(c == "high" ? Color(red: 0.2, green: 0.6, blue: 0.35) : c == "low" ? Color(red: 0.85, green: 0.35, blue: 0.3) : Color(red: 0.9, green: 0.65, blue: 0.2))
                            .frame(width: 7, height: 7)
                    }
                    Text(item.name).font(.serif(16)).foregroundStyle(Theme.ink).lineLimit(2)
                }
                Text("\(item.kcal) cal · \(Int(item.protein.rounded()))P \(Int(item.carbs.rounded()))C \(Int(item.fat.rounded()))F")
                    .font(.serif(12)).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 6)
            HStack(spacing: 4) {
                stepButton("minus") { item.grams = max(5, item.grams - step) }
                Text("\(Int(item.grams))g").font(.serif(15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(minWidth: 52).contentTransition(.numericText(value: item.grams))
                stepButton("plus") { item.grams += step }
            }
            Button(action: remove) { Image(systemName: "xmark").font(.serif(11, weight: .bold)).foregroundStyle(Theme.muted).frame(width: 26, height: 30) }
        }
        .padding(.vertical, 12)
        .animation(.snappy, value: item.grams)
    }

    private var step: Double { item.grams >= 200 ? 25 : item.grams >= 60 ? 10 : 5 }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button { Haptics.select(); action() } label: {
            Image(systemName: icon).font(.serif(12, weight: .bold)).foregroundStyle(Theme.ink)
                .frame(width: 30, height: 30).background(Circle().fill(Theme.card))
        }
    }
}


/// Four solid corner brackets, like a viewfinder.
struct CornerFrame: Shape {
    var corner: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = corner
        p.move(to: CGPoint(x: r.minX, y: r.minY + c)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + c, y: r.minY))
        p.move(to: CGPoint(x: r.maxX - c, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        p.move(to: CGPoint(x: r.maxX, y: r.maxY - c)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        p.move(to: CGPoint(x: r.minX + c, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        return p
    }
}
