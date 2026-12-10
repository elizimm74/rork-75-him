import SwiftUI
import PhotosUI

struct ProfileView: View {
    @Environment(AppStore.self) private var store
    @State private var tab = 0
    @State private var avatarPick: PhotosPickerItem?
    @State private var editingBio = false
    @State private var bioDraft = ""
    @State private var showStats = false
    @State private var progressPick: PhotosPickerItem?
    @State private var showCamera = false
    @State private var viewing: ProgressPhoto?
    @State private var slotDate: Date = .now
    @State private var slotAngle = "Front"
    @State private var showSource = false
    @State private var showLibrary = false
    @State private var confirmReset = false
    @Namespace private var underline

    private var handle: String {
        "@" + store.data.profile.name.lowercased().replacingOccurrences(of: " ", with: "")
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                HStack {
                    CircleIconButton(systemName: "shoeprints.fill") { showStats = true }
                    Spacer()
                    Menu {
                        Button("Edit bio", systemImage: "pencil") { bioDraft = store.data.profile.bio; editingBio = true }
                        Button("Redo onboarding", systemImage: "arrow.counterclockwise") { store.restartOnboarding() }
                        Button("Restart the 75 days", systemImage: "flag", role: .destructive) { confirmReset = true }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.serif(18, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 40, height: 40)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                HStack(alignment: .center, spacing: 16) {
                    PhotosPicker(selection: $avatarPick, matching: .images) {
                        AvatarView(size: 92)
                            .overlay(Circle().strokeBorder(Theme.ink.opacity(0.5), lineWidth: 1.5).padding(-5))
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "camera.fill")
                                    .font(.serif(11, weight: .bold))
                                    .foregroundStyle(Theme.onInk)
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(Theme.ink))
                                    .offset(x: 4, y: 4)
                            }
                    }
                    .buttonStyle(PressableStyle())
                    .onChange(of: avatarPick) { _, item in
                        guard let item else { return }
                        Task {
                            if let data = try? await item.loadTransferable(type: Data.self) { store.setAvatar(data) }
                            avatarPick = nil
                        }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.data.profile.name)
                            .font(.serif(32)).foregroundStyle(Theme.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text(handle).font(.serif(13)).foregroundStyle(Theme.muted)
                        Button {
                            bioDraft = store.data.profile.bio; editingBio = true
                        } label: {
                            Text(store.data.profile.bio.isEmpty ? "Add a bio +" : store.data.profile.bio)
                                .font(.serif(14))
                                .foregroundStyle(store.data.profile.bio.isEmpty ? Theme.muted : Theme.ink.opacity(0.85))
                                .multilineTextAlignment(.leading)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 22)
                .padding(.top, 14)

                HStack(spacing: 0) {
                    miniStat("\(store.dayNumber)", "DAY")
                    miniStat("\(store.score)", "SCORE")
                    miniStat("\(store.dayStreak)", "STREAK")
                    miniStat("\(Int((store.goalProgress * 100).rounded()))%", "GOAL")
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)

                HStack(spacing: 28) {
                    tabButton("Profile", 0)
                    tabButton("Progress", 1)
                    tabButton("Wall", 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
                .padding(.horizontal, 20)

                Group {
                    if tab == 0 { profileTab } else if tab == 1 { progressTab } else { wallTab }
                }
                .padding(.top, 16)
                .transition(.opacity)
            }
            .padding(.bottom, 30)
        }
        .background(VibeBackdrop())
        .alert("Your bio", isPresented: $editingBio) {
            TextField("Disciplined. Day by day.", text: $bioDraft)
            Button("Save") { store.data.profile.bio = bioDraft.trimmingCharacters(in: .whitespaces) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Restart from Day 1? Your daily ticks will be cleared.", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Restart challenge", role: .destructive) { store.resetChallenge() }
        }
        .sheet(isPresented: $showStats) {
            StatsSheet().presentationDetents([.medium])
        }
    }

    private func miniStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.serif(26)).foregroundStyle(Theme.ink)
            Text(label).font(.serif(9, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func tabButton(_ title: String, _ index: Int) -> some View {
        Button {
            Haptics.select()
            withAnimation(.spring(duration: 0.3)) { tab = index }
        } label: {
            Text(title)
                .font(.serif(16, weight: tab == index ? .semibold : .regular))
                .foregroundStyle(tab == index ? Theme.ink : Theme.muted)
                .padding(.bottom, 12)
                .overlay(alignment: .bottom) {
                    if tab == index { Rectangle().fill(Theme.ink).frame(height: 2).matchedGeometryEffect(id: "u", in: underline) }
                }
        }
        .buttonStyle(.plain)
    }

    private let angles = ["Front", "Side", "Back"]

    private var progressTab: some View {
        let cal = Calendar.current
        let photos = store.progressPhotos
        let days = Array(Set(photos.map { cal.startOfDay(for: $0.date) })).sorted(by: >)
            .filter { !cal.isDateInToday($0) }
        return VStack(alignment: .leading, spacing: 26) {
            checkIn(date: .now, title: "Today", photos: photos)
            if days.isEmpty {
                Text("Fill today's three angles. Come back every week and your past check-ins stack up here so you can see the change.")
                    .font(.serif(13)).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.leading)
            }
            ForEach(days, id: \.self) { day in
                checkIn(date: day, title: day.formatted(.dateTime.month(.wide).day().year()), photos: photos)
            }
        }
        .padding(.horizontal, 20)
        .confirmationDialog("Add \(slotAngle.lowercased()) photo", isPresented: $showSource, titleVisibility: .visible) {
            Button("Take photo") { showCamera = true }
            Button("Choose from library") { showLibrary = true }
            Button("Cancel", role: .cancel) {}
        }
        .photosPicker(isPresented: $showLibrary, selection: $progressPick, matching: .images)
        .onChange(of: progressPick) { _, item in
            guard let item else { return }
            let angle = slotAngle, date = slotDate
            Task {
                if let d = try? await item.loadTransferable(type: Data.self) {
                    store.addProgressPhoto(d, angle: angle, date: date); Haptics.success()
                }
                progressPick = nil
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            ProgressCamera { data in
                if let data { store.addProgressPhoto(data, angle: slotAngle, date: slotDate); Haptics.success() }
                showCamera = false
            }.ignoresSafeArea()
        }
        .sheet(item: $viewing) { photo in
            VStack(spacing: 16) {
                if let img = AppStore.loadImage(photo.file) {
                    Image(uiImage: img).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                Text("\(photo.angle ?? "Front") · " + photo.date.formatted(.dateTime.month(.wide).day().year()))
                    .font(.serif(15)).foregroundStyle(Theme.muted)
                Button("Replace photo") {
                    slotDate = photo.date; slotAngle = photo.angle ?? "Front"; viewing = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showSource = true }
                }
                Button("Delete photo", role: .destructive) { store.deleteProgressPhoto(photo.id); viewing = nil }
            }
            .padding(22)
            .background(Theme.canvas)
            .presentationDetents([.large])
        }
    }

    private func checkIn(date: Date, title: String, photos: [ProgressPhoto]) -> some View {
        let cal = Calendar.current
        let dayNum = max(1, (cal.dateComponents([.day], from: cal.startOfDay(for: store.data.startDate), to: cal.startOfDay(for: date)).day ?? 0) + 1)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.serif(18, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                Text(dayNum <= 75 ? "Day \(dayNum)" : "").font(.serif(12)).foregroundStyle(Theme.muted)
            }
            HStack(spacing: 8) {
                ForEach(angles, id: \.self) { angle in
                    let match = photos.first { cal.isDate($0.date, inSameDayAs: date) && ($0.angle ?? "Front") == angle }
                    slot(angle, match, date)
                }
            }
        }
    }

    private func slot(_ angle: String, _ photo: ProgressPhoto?, _ date: Date) -> some View {
        Button {
            Haptics.tap()
            if let photo { viewing = photo } else { slotAngle = angle; slotDate = date; showSource = true }
        } label: {
            Color.clear.aspectRatio(0.72, contentMode: .fit)
                .overlay {
                    if let photo, let img = AppStore.loadImage(photo.file) {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else {
                        ZStack {
                            Theme.card
                            VStack(spacing: 6) {
                                Image(systemName: "plus").font(.system(size: 18, weight: .semibold))
                                Text(angle).font(.serif(12, weight: .semibold))
                            }.foregroundStyle(Theme.muted)
                        }
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if photo != nil {
                        Text(angle).font(.serif(11, weight: .semibold)).foregroundStyle(.white).padding(7)
                            .shadow(color: .black.opacity(0.6), radius: 3)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }

    private var profileTab: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill").font(.serif(22)).foregroundStyle(Theme.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Joined the 75 Him Challenge").font(.serif(15, weight: .semibold))
                    Text("Started \(store.data.startDate.formatted(.dateTime.month(.wide).day()))")
                        .font(.serif(12)).foregroundStyle(Theme.muted)
                }
                Spacer()
            }
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 14)

            HStack(spacing: 12) {
                Image(systemName: "target").font(.serif(22)).foregroundStyle(Theme.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.data.answers.goal?.title ?? "Stay consistent").font(.serif(15, weight: .semibold))
                    Text("75 days, ends \(store.goalDateText)")
                        .font(.serif(12)).foregroundStyle(Theme.muted)
                }
                Spacer()
            }
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 14)

            Menu {
                Link("Suggest a feature", destination: URL(string: "mailto:support@him75.app?subject=Feature%20idea")!)
                Link("Report a bug", destination: URL(string: "mailto:support@him75.app?subject=Bug%20report")!)
                Link("Get help", destination: URL(string: "mailto:support@him75.app?subject=Help")!)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "bubble.left.and.text.bubble.right").font(.serif(20))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("75 Him support").font(.serif(15, weight: .semibold))
                        Text("Suggest a feature, report a bug, get help").font(.serif(12)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.serif(14, weight: .semibold))
                }
                .foregroundStyle(Theme.ink)
                .padding(.vertical, 14)
            }
        }
        .padding(.horizontal, 20)
    }

    private var wallTab: some View {
        let proofs = store.allProofs
        return Group {
            if proofs.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled").font(.serif(30)).foregroundStyle(Theme.muted)
                    Headline("Your **wall** is *empty*", size: 22)
                    Text("Add proof photos to your daily tasks.\nThey'll collect here, day after day.")
                        .font(.serif(13)).foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 40)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                    ForEach(proofs, id: \.self) { file in
                        if let image = AppStore.loadImage(file) {
                            Color.clear
                                .aspectRatio(0.8, contentMode: .fit)
                                .overlay(Image(uiImage: image).resizable().scaledToFill())
                                .clipped()
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 12)
            }
        }
    }
}

private struct StatsSheet: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        VStack(spacing: 20) {
            Headline("*Your* **journey**", size: 28)
                .padding(.top, 28)
            HStack(spacing: 10) {
                stat("\(store.dayNumber)", "day of 75")
                stat("\(store.perfectDays)", "perfect days")
            }
            HStack(spacing: 10) {
                stat("\(store.data.workoutLogs.count)", "workouts")
                stat("\(store.data.workoutLogs.reduce(0) { $0 + $1.setsDone })", "sets done")
            }
            ProgressView(value: Double(store.dayNumber), total: 75)
                .tint(Theme.ink)
            Text("\(75 - store.dayNumber) days to go")
                .font(.serif(16, italic: true))
                .foregroundStyle(Theme.muted)
            Spacer()
        }
        .padding(.horizontal, 22)
        .background(Theme.canvas)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.serif(34))
            Text(label).font(.serif(12)).foregroundStyle(Theme.muted)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .cardStyle(radius: 20)
    }
}


private struct ProgressCamera: UIViewControllerRepresentable {
    let done: (Data?) -> Void
    func makeCoordinator() -> Coord { Coord(done) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    final class Coord: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (Data?) -> Void
        init(_ d: @escaping (Data?) -> Void) { done = d }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9))
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
