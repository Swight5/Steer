import SwiftUI
import SceneKit
import AppKit
import SteerCore

// MARK: - Interactive 3D AirPods Max SceneKit View

struct AirPodsMax3DSceneView: NSViewRepresentable {
    let inspectionMode: VisualInspectionMode
    let showDemoHead: Bool
    let selectedComponent: AirPodsMaxComponentID?
    let previewGesture: GuidePreviewGesture
    let rollDegrees: Double
    let pitchDegrees: Double
    let yawDegrees: Double
    let steeringNormalized: Double
    let forwardImpulseG: Double
    let componentHealthMap: [AirPodsMaxComponentID: HardwarePartHealth]
    let onSelectComponent: (AirPodsMaxComponentID?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelectComponent: onSelectComponent)
    }

    func makeNSView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.backgroundColor = NSColor(calibratedRed: 0.06, green: 0.08, blue: 0.13, alpha: 1.0)
        scnView.antialiasingMode = .multisampling4X
        scnView.allowsCameraControl = true
        scnView.autoenablesDefaultLighting = false
        scnView.rendersContinuously = true

        let scene = context.coordinator.buildScene()
        scnView.scene = scene

        // Click-to-inspect 3D hardware components
        let clickGesture = NSClickGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleClick(_:)))
        scnView.addGestureRecognizer(clickGesture)
        context.coordinator.scnView = scnView

        return scnView
    }

    func updateNSView(_ nsView: SCNView, context: Context) {
        context.coordinator.update(
            inspectionMode: inspectionMode,
            showDemoHead: showDemoHead,
            selectedComponent: selectedComponent,
            previewGesture: previewGesture,
            rollDegrees: rollDegrees,
            pitchDegrees: pitchDegrees,
            yawDegrees: yawDegrees,
            steeringNormalized: steeringNormalized,
            forwardImpulseG: forwardImpulseG,
            componentHealthMap: componentHealthMap
        )
    }

    // MARK: - Scene Builder & Live Updater

    final class Coordinator: NSObject {
        weak var scnView: SCNView?
        let onSelectComponent: (AirPodsMaxComponentID?) -> Void

        private let headphoneRoot = SCNNode()
        private let demoHeadNode = SCNNode()
        private let leftShellNode = SCNNode()
        private let rightShellNode = SCNNode()
        private let leftCushionNode = SCNNode()
        private let rightCushionNode = SCNNode()
        private let leftHaloNode = SCNNode()
        private let rightHaloNode = SCNNode()
        private let pushRingNode = SCNNode()
        private let pullRingNode = SCNNode()

        private var shellMaterials: [SCNMaterial] = []
        private var cushionMaterials: [SCNMaterial] = []
        private var componentNodes: [AirPodsMaxComponentID: [SCNNode]] = [:]
        private var lastInspectionMode: VisualInspectionMode = .exterior
        private var lastPreviewGesture: GuidePreviewGesture = .liveIMU
        private var previewStartTime: TimeInterval = 0
        private var previewTimer: Timer?

        init(onSelectComponent: @escaping (AirPodsMaxComponentID?) -> Void) {
            self.onSelectComponent = onSelectComponent
        }

        deinit {
            previewTimer?.invalidate()
        }

        func buildScene() -> SCNScene {
            let scene = SCNScene()

            // Camera
            let cameraNode = SCNNode()
            cameraNode.camera = SCNCamera()
            cameraNode.camera?.fieldOfView = 40
            cameraNode.position = SCNVector3(0, 0.35, 6.2)
            cameraNode.look(at: SCNVector3(0, 0.05, 0))
            scene.rootNode.addChildNode(cameraNode)

            // Studio 3-point lighting
            let keyLight = SCNNode()
            keyLight.light = SCNLight()
            keyLight.light?.type = .directional
            keyLight.light?.intensity = 1200
            keyLight.light?.color = NSColor(calibratedWhite: 0.98, alpha: 1.0)
            keyLight.position = SCNVector3(4, 6, 6)
            keyLight.look(at: SCNVector3Zero)
            scene.rootNode.addChildNode(keyLight)

            let rimLight = SCNNode()
            rimLight.light = SCNLight()
            rimLight.light?.type = .omni
            rimLight.light?.intensity = 650
            rimLight.light?.color = NSColor(calibratedRed: 0.45, green: 0.72, blue: 1.0, alpha: 1.0)
            rimLight.position = SCNVector3(-5, 3, -4)
            scene.rootNode.addChildNode(rimLight)

            let ambientLight = SCNNode()
            ambientLight.light = SCNLight()
            ambientLight.light?.type = .ambient
            ambientLight.light?.intensity = 420
            ambientLight.light?.color = NSColor(calibratedRed: 0.65, green: 0.72, blue: 0.85, alpha: 1.0)
            scene.rootNode.addChildNode(ambientLight)

            // Subtle floating ground reflection disc
            let stage = SCNCylinder(radius: 2.6, height: 0.02)
            let stageMat = SCNMaterial()
            stageMat.diffuse.contents = NSColor(calibratedRed: 0.11, green: 0.14, blue: 0.22, alpha: 0.55)
            stageMat.metalness.contents = 0.5
            stageMat.roughness.contents = 0.25
            stage.materials = [stageMat]
            let stageNode = SCNNode(geometry: stage)
            stageNode.position = SCNVector3(0, -1.75, 0)
            scene.rootNode.addChildNode(stageNode)

            // Build stylized 3D Demo Head + AirPods Max geometry inside headphoneRoot
            buildDemoHead(into: demoHeadNode)
            headphoneRoot.addChildNode(demoHeadNode)
            buildHeadband(into: headphoneRoot)
            buildEarcup(side: -1, shellContainer: leftShellNode, cushionContainer: leftCushionNode, parent: headphoneRoot)
            buildEarcup(side: +1, shellContainer: rightShellNode, cushionContainer: rightCushionNode, parent: headphoneRoot)
            buildGestureVisualHalos(into: headphoneRoot)

            headphoneRoot.position = SCNVector3(0, 0.0, 0)
            scene.rootNode.addChildNode(headphoneRoot)

            return scene
        }

        private func buildDemoHead(into parent: SCNNode) {
            // Sleek frosted translucent cyber-mannequin 3D Demo Head seated right inside the AirPods Max
            let skinMat = SCNMaterial()
            skinMat.lightingModel = .physicallyBased
            skinMat.diffuse.contents = NSColor(calibratedRed: 0.72, green: 0.82, blue: 0.94, alpha: 1.0)
            skinMat.metalness.contents = 0.18
            skinMat.roughness.contents = 0.35
            skinMat.transparency = 0.78

            let visorMat = SCNMaterial()
            visorMat.lightingModel = .physicallyBased
            visorMat.diffuse.contents = NSColor(calibratedRed: 0.20, green: 0.85, blue: 1.0, alpha: 1.0)
            visorMat.emission.contents = NSColor(calibratedRed: 0.12, green: 0.65, blue: 0.95, alpha: 1.0)
            visorMat.roughness.contents = 0.15

            // Upper Cranium
            let cranium = SCNSphere(radius: 0.92)
            cranium.materials = [skinMat]
            let craniumNode = SCNNode(geometry: cranium)
            craniumNode.scale = SCNVector3(0.95, 1.08, 1.04)
            craniumNode.position = SCNVector3(0, 0.14, 0.02)
            parent.addChildNode(craniumNode)

            // Sculpted Lower Face / Jawline
            let jaw = SCNSphere(radius: 0.72)
            jaw.materials = [skinMat]
            let jawNode = SCNNode(geometry: jaw)
            jawNode.scale = SCNVector3(0.84, 1.05, 0.92)
            jawNode.position = SCNVector3(0, -0.46, 0.14)
            parent.addChildNode(jawNode)

            // Stylized Neck
            let neck = SCNCylinder(radius: 0.38, height: 0.75)
            neck.materials = [skinMat]
            let neckNode = SCNNode(geometry: neck)
            neckNode.position = SCNVector3(0, -1.18, -0.04)
            parent.addChildNode(neckNode)

            // Glowing Forward Gaze Visor (shows exact facing & micro-glance direction!)
            let visor = SCNBox(width: 0.96, height: 0.17, length: 0.14, chamferRadius: 0.07)
            visor.materials = [visorMat]
            let visorNode = SCNNode(geometry: visor)
            visorNode.position = SCNVector3(0, -0.04, 0.88)
            parent.addChildNode(visorNode)

            // Subtle Nose Bridge & Gaze Pointer Dot facing forward (+Z)
            let nose = SCNCapsule(capRadius: 0.075, height: 0.34)
            nose.materials = [skinMat]
            let noseNode = SCNNode(geometry: nose)
            noseNode.position = SCNVector3(0, -0.26, 0.92)
            noseNode.eulerAngles = SCNVector3(0.18, 0, 0)
            parent.addChildNode(noseNode)

            let gazeBeam = SCNCone(topRadius: 0.015, bottomRadius: 0.06, height: 0.42)
            gazeBeam.materials = [visorMat]
            let gazeNode = SCNNode(geometry: gazeBeam)
            gazeNode.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
            gazeNode.position = SCNVector3(0, -0.04, 1.18)
            gazeNode.opacity = 0.65
            parent.addChildNode(gazeNode)
        }

        private func buildHeadband(into parent: SCNNode) {
            // Segmented curved stainless steel arch + soft sky-blue knit canopy
            let radius: CGFloat = 1.48
            let segments = 26
            let steelMat = makeSteelMaterial()
            let canopyMat = SCNMaterial()
            canopyMat.lightingModel = .physicallyBased
            canopyMat.diffuse.contents = NSColor(calibratedRed: 0.46, green: 0.62, blue: 0.78, alpha: 1.0)
            canopyMat.roughness.contents = 0.78
            canopyMat.metalness.contents = 0.08

            for i in 0..<segments {
                let t0 = CGFloat(i) / CGFloat(segments)
                let t1 = CGFloat(i + 1) / CGFloat(segments)
                let angle = CGFloat.pi * (0.12 + 0.76 * (t0 + t1) * 0.5)
                let x = cos(angle) * radius
                let y = sin(angle) * radius + 0.12

                // Outer twin steel rails
                for zOffset in [-0.14, 0.14] as [CGFloat] {
                    let rail = SCNCapsule(capRadius: 0.042, height: 0.22)
                    rail.materials = [steelMat]
                    let railNode = SCNNode(geometry: rail)
                    railNode.position = SCNVector3(x, y, zOffset)
                    railNode.eulerAngles = SCNVector3(0, 0, angle)
                    parent.addChildNode(railNode)
                }

                // Breathable mesh canopy bridge between rails
                let meshSeg = SCNBox(width: 0.18, height: 0.03, length: 0.28, chamferRadius: 0.01)
                meshSeg.materials = [canopyMat]
                let meshNode = SCNNode(geometry: meshSeg)
                meshNode.position = SCNVector3(x, y - 0.02, 0)
                meshNode.eulerAngles = SCNVector3(0, 0, angle - .pi / 2)
                parent.addChildNode(meshNode)
            }

            // Left & Right telescoping polished steel stems
            for side in [-1.0, 1.0] as [CGFloat] {
                let stem = SCNCylinder(radius: 0.055, height: 0.72)
                stem.materials = [steelMat]
                let stemNode = SCNNode(geometry: stem)
                stemNode.position = SCNVector3(side * 1.38, 0.34, 0)
                stemNode.eulerAngles = SCNVector3(0, 0, side * 0.09)
                parent.addChildNode(stemNode)
            }
        }

        private func buildEarcup(
            side: CGFloat,
            shellContainer: SCNNode,
            cushionContainer: SCNNode,
            parent: SCNNode
        ) {
            let cupCenter = SCNVector3(side * 1.34, -0.42, 0)

            // 1. Exterior Anodized Aluminum Shell (Sky Blue / Midnight Aluminum)
            let shellGeo = SCNBox(width: 0.50, height: 1.44, length: 1.12, chamferRadius: 0.24)
            let shellMat = SCNMaterial()
            shellMat.lightingModel = .physicallyBased
            shellMat.diffuse.contents = NSColor(calibratedRed: 0.44, green: 0.63, blue: 0.80, alpha: 1.0)
            shellMat.metalness.contents = 0.82
            shellMat.roughness.contents = 0.26
            shellGeo.materials = [shellMat]
            shellMaterials.append(shellMat)

            let shellMesh = SCNNode(geometry: shellGeo)
            shellContainer.position = cupCenter
            shellContainer.addChildNode(shellMesh)

            // Digital Crown & Noise Control Button on Right Earcup Top
            if side > 0 {
                let crownGeo = SCNCylinder(radius: 0.10, height: 0.14)
                crownGeo.materials = [makeComponentMaterial(base: NSColor(calibratedWhite: 0.85, alpha: 1.0))]
                let crownNode = SCNNode(geometry: crownGeo)
                crownNode.position = SCNVector3(0.05, 0.74, -0.18)
                crownNode.eulerAngles = SCNVector3(0, 0, -0.22)
                tag(crownNode, as: .digitalCrown)
                shellContainer.addChildNode(crownNode)

                let ancBtnGeo = SCNBox(width: 0.08, height: 0.07, length: 0.24, chamferRadius: 0.03)
                ancBtnGeo.materials = [makeComponentMaterial(base: NSColor(calibratedWhite: 0.80, alpha: 1.0))]
                let ancBtnNode = SCNNode(geometry: ancBtnGeo)
                ancBtnNode.position = SCNVector3(0.06, 0.73, 0.16)
                tag(ancBtnNode, as: .digitalCrown)
                shellContainer.addChildNode(ancBtnNode)
            }

            // Exterior Beamforming Microphone Mesh Ports
            for zPos in [-0.34, 0.34] as [CGFloat] {
                let micPort = SCNBox(width: 0.05, height: 0.18, length: 0.06, chamferRadius: 0.02)
                micPort.materials = [makeComponentMaterial(base: NSColor(calibratedWhite: 0.25, alpha: 1.0))]
                let micNode = SCNNode(geometry: micPort)
                micNode.position = SCNVector3(side * 0.24, -0.30, zPos)
                tag(micNode, as: .microphones)
                shellContainer.addChildNode(micNode)
            }

            parent.addChildNode(shellContainer)

            // 2. Inner Magnetic Memory-Foam Cushion
            let cushionGeo = SCNBox(width: 0.28, height: 1.40, length: 1.08, chamferRadius: 0.22)
            let cushionMat = SCNMaterial()
            cushionMat.lightingModel = .physicallyBased
            cushionMat.diffuse.contents = NSColor(calibratedRed: 0.24, green: 0.33, blue: 0.44, alpha: 1.0)
            cushionMat.roughness.contents = 0.90
            cushionMat.metalness.contents = 0.02
            cushionGeo.materials = [cushionMat]
            cushionMaterials.append(cushionMat)

            let cushionMesh = SCNNode(geometry: cushionGeo)
            cushionContainer.position = SCNVector3(side * 1.02, -0.42, 0)
            cushionContainer.addChildNode(cushionMesh)
            parent.addChildNode(cushionContainer)

            // 3. INTERNAL HARDWARE CORE (Stays anchored inside the earcup chamber!)
            let internalsRoot = SCNNode()
            internalsRoot.position = SCNVector3(side * 1.24, -0.42, 0)

            // Main dark logic PCB substrate
            let pcb = SCNBox(width: 0.04, height: 1.04, length: 0.78, chamferRadius: 0.04)
            let pcbMat = SCNMaterial()
            pcbMat.lightingModel = .physicallyBased
            pcbMat.diffuse.contents = NSColor(calibratedRed: 0.08, green: 0.13, blue: 0.18, alpha: 1.0)
            pcbMat.roughness.contents = 0.45
            pcb.materials = [pcbMat]
            let pcbNode = SCNNode(geometry: pcb)
            pcbNode.position = SCNVector3(side * 0.08, 0, 0)
            internalsRoot.addChildNode(pcbNode)

            // 🔊 40mm Apple Dynamic Driver + Copper Voice Coil
            let driverCone = SCNCylinder(radius: 0.32, height: 0.12)
            driverCone.materials = [makeComponentMaterial(base: NSColor(calibratedRed: 0.18, green: 0.22, blue: 0.28, alpha: 1.0))]
            let driverNode = SCNNode(geometry: driverCone)
            driverNode.eulerAngles = SCNVector3(0, 0, CGFloat.pi / 2)
            driverNode.position = SCNVector3(-side * 0.04, -0.02, 0)
            tag(driverNode, as: .dynamicDriver)
            internalsRoot.addChildNode(driverNode)

            let coil = SCNTorus(ringRadius: 0.22, pipeRadius: 0.035)
            coil.materials = [makeComponentMaterial(base: NSColor(calibratedRed: 0.85, green: 0.48, blue: 0.22, alpha: 1.0))]
            let coilNode = SCNNode(geometry: coil)
            coilNode.eulerAngles = SCNVector3(0, 0, CGFloat.pi / 2)
            coilNode.position = SCNVector3(side * 0.01, -0.02, 0)
            tag(coilNode, as: .dynamicDriver)
            internalsRoot.addChildNode(coilNode)

            // 🧭 6-DoF IMU Chip (Gyroscope + Accelerometer)
            let imuBox = SCNBox(width: 0.10, height: 0.22, length: 0.22, chamferRadius: 0.02)
            imuBox.materials = [makeComponentMaterial(base: NSColor(calibratedRed: 0.16, green: 0.78, blue: 0.46, alpha: 1.0))]
            let imuNode = SCNNode(geometry: imuBox)
            imuNode.position = SCNVector3(side * 0.14, 0.28, -0.18)
            tag(imuNode, as: .imuSensor)
            internalsRoot.addChildNode(imuNode)

            // 🧠 Apple H1 Chip
            let h1Box = SCNBox(width: 0.08, height: 0.26, length: 0.26, chamferRadius: 0.02)
            h1Box.materials = [makeComponentMaterial(base: NSColor(calibratedRed: 0.24, green: 0.46, blue: 0.92, alpha: 1.0))]
            let h1Node = SCNNode(geometry: h1Box)
            h1Node.position = SCNVector3(side * 0.14, 0.24, 0.18)
            tag(h1Node, as: .h1Chip)
            internalsRoot.addChildNode(h1Node)

            // 📡 Bluetooth 5.0 Antenna Strip (upper rim arc)
            let btStrip = SCNBox(width: 0.07, height: 0.08, length: 0.56, chamferRadius: 0.02)
            btStrip.materials = [makeComponentMaterial(base: NSColor(calibratedRed: 0.92, green: 0.74, blue: 0.25, alpha: 1.0))]
            let btNode = SCNNode(geometry: btStrip)
            btNode.position = SCNVector3(side * 0.13, 0.50, 0)
            tag(btNode, as: .bluetoothAntenna)
            internalsRoot.addChildNode(btNode)

            // 👁️ Optical Head-Detection Sensor (inner window)
            let optCyl = SCNCylinder(radius: 0.085, height: 0.08)
            optCyl.materials = [makeComponentMaterial(base: NSColor(calibratedRed: 0.72, green: 0.28, blue: 0.88, alpha: 1.0))]
            let optNode = SCNNode(geometry: optCyl)
            optNode.eulerAngles = SCNVector3(0, 0, CGFloat.pi / 2)
            optNode.position = SCNVector3(-side * 0.10, 0.36, 0.18)
            tag(optNode, as: .opticalSensor)
            internalsRoot.addChildNode(optNode)

            // 🧲 Smart Case Hall-Effect Magnet Sensor (lower rim)
            let hallBox = SCNBox(width: 0.10, height: 0.12, length: 0.28, chamferRadius: 0.02)
            hallBox.materials = [makeComponentMaterial(base: NSColor(calibratedRed: 0.90, green: 0.38, blue: 0.32, alpha: 1.0))]
            let hallNode = SCNNode(geometry: hallBox)
            hallNode.position = SCNVector3(side * 0.12, -0.48, 0)
            tag(hallNode, as: .hallMagnetSensor)
            internalsRoot.addChildNode(hallNode)

            // 🔋 Dual-Cell Li-Ion Battery Pack (inside Right cup lower half)
            if side > 0 {
                let batBox = SCNBox(width: 0.14, height: 0.42, length: 0.58, chamferRadius: 0.03)
                batBox.materials = [makeComponentMaterial(base: NSColor(calibratedRed: 0.20, green: 0.65, blue: 0.48, alpha: 1.0))]
                let batNode = SCNNode(geometry: batBox)
                batNode.position = SCNVector3(side * 0.12, -0.22, 0)
                tag(batNode, as: .batteryPack)
                internalsRoot.addChildNode(batNode)
            }

            parent.addChildNode(internalsRoot)
        }

        private func buildGestureVisualHalos(into parent: SCNNode) {
            // Left Steering Arc Halo
            let leftArc = SCNTorus(ringRadius: 2.02, pipeRadius: 0.038)
            let leftMat = SCNMaterial()
            leftMat.diffuse.contents = NSColor.systemPurple
            leftMat.emission.contents = NSColor.systemPurple
            leftArc.materials = [leftMat]
            leftHaloNode.geometry = leftArc
            leftHaloNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
            leftHaloNode.position = SCNVector3(-0.35, 0.0, 0)
            leftHaloNode.opacity = 0.0
            parent.addChildNode(leftHaloNode)

            // Right Steering Arc Halo
            let rightArc = SCNTorus(ringRadius: 2.02, pipeRadius: 0.038)
            let rightMat = SCNMaterial()
            rightMat.diffuse.contents = NSColor.systemBlue
            rightMat.emission.contents = NSColor.systemBlue
            rightArc.materials = [rightMat]
            rightHaloNode.geometry = rightArc
            rightHaloNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
            rightHaloNode.position = SCNVector3(0.35, 0.0, 0)
            rightHaloNode.opacity = 0.0
            parent.addChildNode(rightHaloNode)

            // Forward Push = Single Click Ring (in front of wheel)
            let pushRing = SCNTorus(ringRadius: 1.15, pipeRadius: 0.045)
            let pushMat = SCNMaterial()
            pushMat.diffuse.contents = NSColor.systemGreen
            pushMat.emission.contents = NSColor.systemGreen
            pushRing.materials = [pushMat]
            pushRingNode.geometry = pushRing
            pushRingNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
            pushRingNode.position = SCNVector3(0, -0.2, 1.05)
            pushRingNode.opacity = 0.0
            parent.addChildNode(pushRingNode)

            // Back Pull = Double Click Ring (behind wheel)
            let pullRing = SCNTorus(ringRadius: 1.15, pipeRadius: 0.045)
            let pullMat = SCNMaterial()
            pullMat.diffuse.contents = NSColor.systemOrange
            pullMat.emission.contents = NSColor.systemOrange
            pullRing.materials = [pullMat]
            pullRingNode.geometry = pullRing
            pullRingNode.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
            pullRingNode.position = SCNVector3(0, -0.2, -1.05)
            pullRingNode.opacity = 0.0
            parent.addChildNode(pullRingNode)
        }

        private func makeSteelMaterial() -> SCNMaterial {
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = NSColor(calibratedWhite: 0.86, alpha: 1.0)
            mat.metalness.contents = 0.94
            mat.roughness.contents = 0.16
            return mat
        }

        private func makeComponentMaterial(base: NSColor) -> SCNMaterial {
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = base
            mat.metalness.contents = 0.45
            mat.roughness.contents = 0.35
            return mat
        }

        private func tag(_ node: SCNNode, as part: AirPodsMaxComponentID) {
            node.name = "part:\(part.rawValue)"
            componentNodes[part, default: []].append(node)
        }

        // MARK: - Live State & Animation Updates

        func update(
            inspectionMode: VisualInspectionMode,
            showDemoHead: Bool,
            selectedComponent: AirPodsMaxComponentID?,
            previewGesture: GuidePreviewGesture,
            rollDegrees: Double,
            pitchDegrees: Double,
            yawDegrees: Double,
            steeringNormalized: Double,
            forwardImpulseG: Double,
            componentHealthMap: [AirPodsMaxComponentID: HardwarePartHealth]
        ) {
            demoHeadNode.isHidden = !showDemoHead
            // 1. Exterior / X-Ray / Exploded Internals animation
            if inspectionMode != lastInspectionMode {
                lastInspectionMode = inspectionMode
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.42
                switch inspectionMode {
                case .exterior:
                    shellMaterials.forEach { $0.transparency = 1.0 }
                    cushionMaterials.forEach { $0.transparency = 1.0 }
                    leftShellNode.position = SCNVector3(-1.34, -0.42, 0)
                    rightShellNode.position = SCNVector3(1.34, -0.42, 0)
                    leftCushionNode.position = SCNVector3(-1.02, -0.42, 0)
                    rightCushionNode.position = SCNVector3(1.02, -0.42, 0)
                case .xray:
                    shellMaterials.forEach { $0.transparency = 0.24 }
                    cushionMaterials.forEach { $0.transparency = 0.30 }
                    leftShellNode.position = SCNVector3(-1.34, -0.42, 0)
                    rightShellNode.position = SCNVector3(1.34, -0.42, 0)
                    leftCushionNode.position = SCNVector3(-1.02, -0.42, 0)
                    rightCushionNode.position = SCNVector3(1.02, -0.42, 0)
                case .exploded:
                    shellMaterials.forEach { $0.transparency = 0.88 }
                    cushionMaterials.forEach { $0.transparency = 0.45 }
                    leftShellNode.position = SCNVector3(-2.55, -0.42, 0)
                    rightShellNode.position = SCNVector3(2.55, -0.42, 0)
                    leftCushionNode.position = SCNVector3(-0.72, -0.42, 0)
                    rightCushionNode.position = SCNVector3(0.72, -0.42, 0)
                }
                SCNTransaction.commit()
            }

            // 2. Live Component Health Glow & Selection Highlight
            for (part, nodes) in componentNodes {
                let health = componentHealthMap[part] ?? .standby
                let isSelected = (part == selectedComponent)
                let emissionColor: NSColor
                if isSelected {
                    emissionColor = NSColor.systemYellow
                } else {
                    switch health {
                    case .working: emissionColor = NSColor(calibratedRed: 0.12, green: 0.88, blue: 0.42, alpha: 1.0)
                    case .active: emissionColor = NSColor(calibratedRed: 0.20, green: 0.56, blue: 1.0, alpha: 1.0)
                    case .attention: emissionColor = NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.08, alpha: 1.0)
                    case .standby: emissionColor = NSColor(calibratedWhite: 0.12, alpha: 1.0)
                    case .offline: emissionColor = NSColor.black
                    }
                }
                for node in nodes {
                    node.geometry?.firstMaterial?.emission.contents = emissionColor
                    node.scale = isSelected ? SCNVector3(1.18, 1.18, 1.18) : SCNVector3(1, 1, 1)
                }
            }

            // 3. Preview Gesture vs Live IMU Orientation
            if previewGesture != lastPreviewGesture {
                lastPreviewGesture = previewGesture
                previewStartTime = Date().timeIntervalSinceReferenceDate
                previewTimer?.invalidate()
                if previewGesture != .liveIMU {
                    previewTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                        self?.animatePreviewFrame()
                    }
                }
            }

            if previewGesture == .liveIMU {
                let rad = Double.pi / 180.0
                let clampedRoll = max(-65, min(65, rollDegrees)) * rad
                let clampedPitch = max(-45, min(45, pitchDegrees)) * rad
                let clampedYaw = max(-55, min(55, yawDegrees)) * rad

                // Apply live orientation & forward/back translation pulse
                headphoneRoot.eulerAngles = SCNVector3(
                    CGFloat(clampedPitch),
                    CGFloat(clampedYaw * 0.35),
                    CGFloat(-clampedRoll)
                )
                let zShift = max(-0.55, min(0.55, forwardImpulseG * 0.7))
                headphoneRoot.position = SCNVector3(0, 0, CGFloat(zShift))

                leftHaloNode.opacity = steeringNormalized < -0.05 ? CGFloat(min(1.0, abs(steeringNormalized) * 0.85)) : 0.0
                rightHaloNode.opacity = steeringNormalized > 0.05 ? CGFloat(min(1.0, abs(steeringNormalized) * 0.85)) : 0.0
                pushRingNode.opacity = forwardImpulseG > 0.22 ? CGFloat(min(1.0, forwardImpulseG * 1.4)) : 0.0
                pullRingNode.opacity = forwardImpulseG < -0.22 ? CGFloat(min(1.0, abs(forwardImpulseG) * 1.4)) : 0.0
            }
        }

        private func animatePreviewFrame() {
            let t = Date().timeIntervalSinceReferenceDate - previewStartTime
            let wave = sin(t * 2.8)
            let pulse = max(0, sin(t * 3.5))

            leftHaloNode.opacity = 0
            rightHaloNode.opacity = 0
            pushRingNode.opacity = 0
            pullRingNode.opacity = 0

            switch lastPreviewGesture {
            case .liveIMU:
                break
            case .turnLeft:
                let angle = 0.55 * (0.5 + 0.5 * wave)
                headphoneRoot.eulerAngles = SCNVector3(0, 0, CGFloat(angle))
                headphoneRoot.position = SCNVector3Zero
                leftHaloNode.opacity = CGFloat(0.35 + 0.55 * (0.5 + 0.5 * wave))
            case .turnRight:
                let angle = -0.55 * (0.5 + 0.5 * wave)
                headphoneRoot.eulerAngles = SCNVector3(0, 0, CGFloat(angle))
                headphoneRoot.position = SCNVector3Zero
                rightHaloNode.opacity = CGFloat(0.35 + 0.55 * (0.5 + 0.5 * wave))
            case .pushClick:
                headphoneRoot.eulerAngles = SCNVector3Zero
                headphoneRoot.position = SCNVector3(0, 0, CGFloat(0.58 * pulse))
                pushRingNode.opacity = CGFloat(pulse)
            case .pullDoubleClick:
                headphoneRoot.eulerAngles = SCNVector3Zero
                headphoneRoot.position = SCNVector3(0, 0, CGFloat(-0.58 * pulse))
                pullRingNode.opacity = CGFloat(pulse)
            case .tiltUpDown:
                headphoneRoot.eulerAngles = SCNVector3(CGFloat(0.42 * wave), 0, 0)
                headphoneRoot.position = SCNVector3Zero
            case .volumeTwist:
                headphoneRoot.eulerAngles = SCNVector3(0, 0, CGFloat(0.65 * wave))
                headphoneRoot.position = SCNVector3Zero
                leftHaloNode.opacity = wave > 0 ? CGFloat(wave * 0.7) : 0
                rightHaloNode.opacity = wave < 0 ? CGFloat(-wave * 0.7) : 0
            case .slideFlick:
                let flick = sin(t * 4.5) > 0.65 ? 0.55 : 0.0
                headphoneRoot.eulerAngles = SCNVector3(0, 0, CGFloat(-flick))
                headphoneRoot.position = SCNVector3Zero
                rightHaloNode.opacity = CGFloat(flick > 0.1 ? 0.85 : 0.0)
            }
        }

        @objc func handleClick(_ recognizer: NSClickGestureRecognizer) {
            guard let scnView else { return }
            let loc = recognizer.location(in: scnView)
            let hits = scnView.hitTest(loc, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
            for hit in hits {
                if let name = hit.node.name, name.hasPrefix("part:") {
                    let raw = String(name.dropFirst(5))
                    if let part = AirPodsMaxComponentID(rawValue: raw) {
                        onSelectComponent(part)
                        return
                    }
                }
            }
        }
    }
}

// MARK: - Complete 3D Hardware Inspector + Emoji Utility Guide Panel

struct AirPodsMax3DLabView: View {
    @EnvironmentObject private var controller: SteerController
    @EnvironmentObject private var uiState: SteerUIState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Top Bluetooth Keep-Alive & Cursor Control Action Bar
                connectionFixBar

                // Interactive 3D Viewport + Hardware Inspector Split
                HStack(alignment: .top, spacing: 16) {
                    // Left: Live 3D AirPods Max Canvas
                    VStack(spacing: 10) {
                        HStack {
                            Label("Interactive 3D AirPods Max + Demo Head", systemImage: "cube.transparent")
                                .font(.headline)
                            Spacer()
                            Toggle("👤 3D Head", isOn: $uiState.show3DDemoHead)
                                .toggleStyle(.button)
                                .controlSize(.small)
                            Picker("View", selection: $uiState.visualInspectionMode) {
                                ForEach(VisualInspectionMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 210)
                        }

                        ZStack(alignment: .topLeading) {
                            AirPodsMax3DSceneView(
                                inspectionMode: uiState.visualInspectionMode,
                                showDemoHead: uiState.show3DDemoHead,
                                selectedComponent: uiState.selected3DComponent,
                                previewGesture: uiState.activeGuidePreview,
                                rollDegrees: controller.telemetry.relativeRollDegrees,
                                pitchDegrees: controller.telemetry.relativePitchDegrees,
                                yawDegrees: controller.telemetry.relativeYawDegrees,
                                steeringNormalized: controller.telemetry.steeringNormalized,
                                forwardImpulseG: controller.telemetry.forwardImpulseG,
                                componentHealthMap: Dictionary(
                                    uniqueKeysWithValues: AirPodsMaxComponentID.allCases.map { ($0, controller.componentHealth(for: $0).0) }
                                ),
                                onSelectComponent: { part in
                                    uiState.selected3DComponent = part
                                    if part != nil && uiState.visualInspectionMode == .exterior {
                                        uiState.visualInspectionMode = .xray
                                    }
                                }
                            )
                            .frame(height: 360)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.secondary.opacity(0.25)))

                            // Floating 3D Status Pill
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(controller.isReceivingMotionPackets ? Color.green : Color.orange)
                                    .frame(width: 8, height: 8)
                                Text(uiState.activeGuidePreview == .liveIMU
                                     ? (controller.isReceivingMotionPackets ? "LIVE \(Int(controller.sampleRateHz)) Hz • \(Int(controller.telemetry.relativeRollDegrees))°" : "Drag to orbit 3D • Switch to X-Ray/Internals")
                                     : "3D Guide Preview: \(uiState.activeGuidePreview.rawValue)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.black.opacity(0.55), in: Capsule())
                            .padding(10)
                        }

                        // Preview Gesture Selector Strip right under 3D model
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(GuidePreviewGesture.allCases) { gesture in
                                    Button {
                                        uiState.activeGuidePreview = gesture
                                    } label: {
                                        Text(gesture.rawValue)
                                            .font(.caption.weight(.medium))
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 5)
                                            .background(
                                                uiState.activeGuidePreview == gesture ? Color.accentColor : Color.secondary.opacity(0.14),
                                                in: Capsule()
                                            )
                                            .foregroundStyle(uiState.activeGuidePreview == gesture ? .white : .primary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    // Right: Internal & External Hardware Status Inspector
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Hardware Inside & Out")
                                .font(.headline)
                            Spacer()
                            Text("Click any part")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        ScrollView {
                            VStack(spacing: 6) {
                                ForEach(AirPodsMaxComponentID.allCases) { part in
                                    let (health, detail) = controller.componentHealth(for: part)
                                    let isSelected = uiState.selected3DComponent == part
                                    Button {
                                        uiState.selected3DComponent = isSelected ? nil : part
                                        if !isSelected && uiState.visualInspectionMode == .exterior {
                                            uiState.visualInspectionMode = .xray
                                        }
                                    } label: {
                                        HStack(spacing: 8) {
                                            Text(part.emoji)
                                                .font(.title3)
                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack {
                                                    Text(part.title)
                                                        .font(.caption.weight(.semibold))
                                                        .foregroundStyle(.primary)
                                                    Spacer()
                                                    healthBadge(health)
                                                }
                                                Text(detail)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(2)
                                                    .multilineTextAlignment(.leading)
                                            }
                                        }
                                        .padding(8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 9)
                                                .fill(isSelected ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9)
                                                .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.15))
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .frame(height: 360)

                        if let part = uiState.selected3DComponent {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(part.emoji) \(part.title) — \(part.locationLabel)")
                                    .font(.caption.weight(.bold))
                                Text(part.steerRole)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                        }
                    }
                    .frame(width: 315)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Bluetooth Keep-Alive & Cursor Control Bar

    private var connectionFixBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(controller.isReceivingMotionPackets ? "🟢" : (controller.isMagicMouseConnected ? "🔵" : "🟡"))
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text("Seamless Multi-Input Cursor Engine")
                            .font(.subheadline.weight(.semibold))
                        Text(controller.activeInputSourceLabel)
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.16), in: Capsule())
                            .foregroundStyle(.blue)
                    }
                    Text("Mouse & Trackpad: Native Direct (\(controller.physicalPointerEventCount) events) • AirPods: \(controller.connectionDiagnosticSummary)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Keep-Alive: \(controller.isKeepAliveActive ? "ON" : "OFF") • Dropouts: \(controller.packetDropoutCount) • Recoveries: \(controller.streamRecoveryCount) • Clicks/Typing: \(controller.settings.enableClicksAndTyping ? "ON" : "Paused")")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()

                Button {
                    controller.toggleAirType()
                } label: {
                    Label(controller.isAirTypeActive ? "AirType ON (⌥T)" : "⌨️ AirType (⌥T)", systemImage: "keyboard")
                }
                .buttonStyle(.borderedProminent)
                .tint(controller.isAirTypeActive ? .cyan : .indigo)
                .controlSize(.small)

                Button {
                    controller.connectDevice(.airPodsMax)
                } label: {
                    Label("Connect Max", systemImage: "airpodsmax")
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .controlSize(.small)

                Button {
                    controller.testCursorNudge()
                } label: {
                    Text("Test Cursor")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            // Calibration + Cursor Feel Strip (No mode switching needed in Seamless mode!)
            HStack(spacing: 8) {
                quickModeButton(label: "✨ Seamless (Mouse + Trackpad + Head)", mode: .seamlessMultiInput, tint: .blue)
                quickModeButton(label: "⏸️ Pause Head", mode: .off, tint: .secondary)
                quickModeButton(label: "🏎️ Game Wheel", mode: .maxRacingWheel, tint: .purple)

                Divider().frame(height: 18)

                Picker("Tracking Style", selection: $controller.settings.cursorStyle) {
                    ForEach(CursorControlStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 215)

                Spacer()

                Button {
                    controller.startNeutralCalibration()
                } label: {
                    Label("Calibrate (⌥Z)", systemImage: "scope")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .help("Sit upright facing forward and click to lock neutral pose & subtract gyro drift bias")

                Button {
                    controller.startGuidedCaseCalibration()
                } label: {
                    Label("Case Wizard", systemImage: "safari")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("2-step calibration (Hold Still → Tilt UP ~10°) for headphones rotated inside a rubber case")
            }

            // Live Scroll/Swipe Hold Button + Drag Hold + Click Sensitivity Quick Bar
            HStack(spacing: 8) {
                Button {
                    controller.toggleDragHold()
                } label: {
                    Text(controller.isDraggingActive ? "✊ DRAGGING (Drop ⌥D)" : "✊ Drag Hold (⌥D)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(controller.isDraggingActive ? Color.orange : Color.secondary.opacity(0.16), in: Capsule())
                        .foregroundStyle(controller.isDraggingActive ? .white : .primary)
                }
                .buttonStyle(.plain)

                // Interactive Press-and-Hold button right in Steer!
                Text(controller.isScrollSwipeActive ? "📜 SCROLL & SWIPE ACTIVE" : "✊ Hold Scroll")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(controller.isScrollSwipeActive ? Color.green : Color.indigo.opacity(0.18), in: Capsule())
                    .foregroundStyle(controller.isScrollSwipeActive ? .white : .primary)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in
                                if !controller.isScrollSwipeButtonHeld {
                                    controller.isScrollSwipeButtonHeld = true
                                    controller.isScrollSwipeActive = true
                                }
                            }
                            .onEnded { _ in
                                controller.isScrollSwipeButtonHeld = false
                                controller.isScrollSwipeActive = controller.isCrownScrollToggled || InputInjector.isHoldKeyCurrentlyDown(controller.settings.scrollHoldKey)
                            }
                    )

                Picker("Hold Key", selection: $controller.settings.scrollHoldKey) {
                    ForEach(ScrollHoldKeyChoice.allCases) { key in
                        Text(key.rawValue).tag(key)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 145)

                Picker("Click Ease", selection: $controller.settings.clickSensitivityPreset) {
                    ForEach(ClickSensitivityPreset.allCases) { preset in
                        Text("Click: \(preset.rawValue)").tag(preset)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 175)
                .onChange(of: controller.settings.clickSensitivityPreset) { _, newPreset in
                    controller.settings.clickPushThresholdG = newPreset.pushG
                    controller.settings.clickPullThresholdG = newPreset.pullG
                }

                Spacer()

                Toggle("Clicks & Swipe", isOn: $controller.settings.enableClicksAndTyping)
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            // Live calibration prompt when running Neutral or 2-step Case calibration
            if controller.telemetry.calibrationPhase == .samplingNeutral || controller.telemetry.calibrationPhase == .waitingForTiltUp {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(controller.telemetry.calibrationPhase.rawValue)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.blue)
                    Spacer()
                }
                .padding(8)
                .background(.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            // Compact live tracking telemetry pill strip
            HStack(spacing: 14) {
                Text(String(format: "Rel Yaw: %+.1f°", controller.telemetry.relativeYawDegrees))
                Text(String(format: "Rel Pitch: %+.1f°", controller.telemetry.relativePitchDegrees))
                Text(String(format: "Cup Tilt: %.0f°%@", controller.telemetry.earcupTiltFromUprightDeg, controller.telemetry.earcupTiltFromUprightDeg > 55 ? " (Flat/Case)" : " (Upright)"))
                Text(String(format: "Gyro Bias: %.3f rad/s", controller.telemetry.gyroBiasMagnitudeRadPerSec))
                Spacer()
                Text(controller.telemetry.isStationary ? "● Still (Drift Clamped)" : "● Moving")
                    .foregroundStyle(controller.telemetry.isStationary ? .green : .blue)
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)

            if !controller.isAccessibilityGranted {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Accessibility permission needs a quick refresh (after an app update, toggle Steer OFF then ON in System Settings → Privacy & Security → Accessibility so macOS trusts the updated build).")
                        .font(.caption2)
                    Spacer()
                    Button("Open Accessibility") {
                        controller.requestAccessibilityPermission()
                    }
                    .controlSize(.mini)
                    .buttonStyle(.borderedProminent)
                }
                .padding(8)
                .background(.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            }

            if let err = controller.lastErrorMessage {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(.red)
                    Text("CoreMotion status: \(err)")
                        .font(.caption2)
                        .foregroundStyle(.red)
                    Spacer()
                    Button("Motion Settings") { controller.openMotionSettings() }
                        .controlSize(.mini)
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(controller.isKeepAliveActive && controller.isAirPodsAudioRouted ? Color.green.opacity(0.45) : Color.orange.opacity(0.4)))
    }

    private func quickModeButton(label: String, mode: SteerModeID, tint: Color) -> some View {
        let active = controller.activeMode == mode
        return Button {
            controller.activeMode = mode
            if mode != .off {
                controller.recenterWheel()
            }
        } label: {
            Text(label)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(active ? tint : Color.secondary.opacity(0.13), in: Capsule())
                .foregroundStyle(active ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func healthBadge(_ health: HardwarePartHealth) -> some View {
        let color: Color
        switch health {
        case .working: color = .green
        case .active: color = .blue
        case .attention: color = .orange
        case .standby: color = .secondary
        case .offline: color = .gray
        }
        return Text(health.rawValue)
            .font(.system(size: 9, weight: .bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }
}
