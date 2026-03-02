//
//  ContentView.swift
//  Test 3D model
//
//  Created by Mac Mini on 2/3/26.
//

import UIKit
import SwiftUI
import SceneKit
import GLTFKit2

// MARK: - SwiftUI Entry Point

struct ContentView: View {
    var body: some View {
        GLTFViewControllerRepresentable()
            .ignoresSafeArea()
    }
}

// MARK: - UIViewControllerRepresentable Wrapper

struct GLTFViewControllerRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> GLTFViewController {
        return GLTFViewController()
    }

    func updateUIViewController(_ uiViewController: GLTFViewController, context: Context) {}
}

// MARK: - ViewController (from video tutorial)

class GLTFViewController: UIViewController {

    // Scene view to render 3D content
    var sceneView: SCNView!

    // Root node container for the GLTF model
    var assetContainerNode = SCNNode()

    // Camera orbit node (rotates around target)
    var cameraOrbitNode = SCNNode()
    var cameraNode = SCNNode()

    // Camera distance limits
    let minZoomDistance: Float = 1.0
    let maxZoomDistance: Float = 20.0
    var cameraDistance: Float = 5.0

    // Track rotation angles
    var currentAngleX: Float = 0
    var currentAngleY: Float = 0

    override func viewDidLoad() {
        super.viewDidLoad()

        setupSceneView()
        setupScene()
        loadGLTFModel()
    }

    // MARK: - Setup Scene View

    func setupSceneView() {
        sceneView = SCNView(frame: self.view.bounds)
        sceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sceneView.backgroundColor = UIColor.black

        // Enable antialiasing for smoother edges
        sceneView.antialiasingMode = .multisampling4X

        // Enable default lighting
        sceneView.autoenablesDefaultLighting = true

        // Disable default camera control — we use custom gestures
        sceneView.allowsCameraControl = true

        sceneView.showsStatistics = true

        // Add custom gestures: rotate (1-finger pan) + zoom (pinch)
        // let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        // sceneView.addGestureRecognizer(panGesture)
        //
        // let pinchGesture = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        // sceneView.addGestureRecognizer(pinchGesture)

        self.view.addSubview(sceneView)
    }

    // MARK: - Setup Scene and Camera

    func setupScene() {
        let scene = SCNScene()

        // Setup camera with orbit node for constrained rotation
        let camera = SCNCamera()
        camera.zNear = 0.1
        camera.zFar = 100
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, cameraDistance)

        cameraOrbitNode.addChildNode(cameraNode)
        scene.rootNode.addChildNode(cameraOrbitNode)

        // Add root container node for GLTF model
        scene.rootNode.addChildNode(assetContainerNode)

        sceneView.scene = scene
        sceneView.pointOfView = cameraNode
    }

    // MARK: - Gesture Handlers

    @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: sceneView)
        // Companion-style rotation (Grok):
        // Gentle tilt/pitch — model stays mostly front-facing
        currentAngleY += Float(translation.x) * 0.005
        currentAngleX -= Float(translation.y) * 0.005
        // Horizontal: ±30° — subtle left/right turn to see side of face
        currentAngleY = max(-.pi / 6, min(.pi / 6, currentAngleY))
        // Vertical: ±15° — slight up/down nod
        currentAngleX = max(-.pi / 12, min(.pi / 12, currentAngleX))
        // Rotate the model itself (not camera) so it turns in the drag direction
        assetContainerNode.eulerAngles = SCNVector3(currentAngleX, currentAngleY, 0)
        gesture.setTranslation(.zero, in: sceneView)
    }

    @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        if gesture.state == .changed {
            cameraDistance /= Float(gesture.scale)
            cameraDistance = max(minZoomDistance, min(maxZoomDistance, cameraDistance))
            cameraNode.position = SCNVector3(0, 0, cameraDistance)
            gesture.scale = 1.0
        }
    }

    // MARK: - Load GLTF Model (adapted for GLTFKit2)

    func loadGLTFModel() {
        guard let url = Bundle.main.url(forResource:
                                             // "BrainStem"
                                          "mesh_textured"
                                        , withExtension: "glb") else {
            print("Model file not found")
            return
        }

        // Load the asset asynchronously using GLTFKit2 callback API
        GLTFAsset.load(with: url, options: [:]) { (progress, status, maybeAsset, maybeError, _) in
            if let error = maybeError {
                print("Error loading GLTF asset: \(error.localizedDescription)")
                return
            }

            if status == .complete, let asset = maybeAsset {
                self.prepareAsset(asset) {
                    print("GLTF model loaded and prepared.")
                }
            }
        }
    }

    // MARK: - Prepare Asset for Rendering

    func prepareAsset(_ asset: GLTFAsset, completion: @escaping () -> Void) {
        // Use GLTFSCNSceneSource to get both scene and animations
        let sceneSource = GLTFSCNSceneSource(asset: asset)
        guard let assetScene = sceneSource.defaultScene else {
            print("Failed to create SceneKit scene from GLTF asset")
            completion()
            return
        }

        // Add all child nodes from the asset scene to the container node
        for childNode in assetScene.rootNode.childNodes {
            self.assetContainerNode.addChildNode(childNode)
        }

        // Apply animations from the scene source to the root node
        let animations = sceneSource.animations
        print("Found \(animations.count) animation(s) in GLTF asset")
        for gltfAnimation in animations {
            let name = gltfAnimation.name ?? "unnamed"
            let player = gltfAnimation.animationPlayer
            player.animation.repeatCount = .infinity
            self.assetContainerNode.addAnimationPlayer(player, forKey: name)
            player.play()
            print("  Playing animation '\(name)' (duration: \(player.animation.duration)s)")
        }

        completion()
    }
}

#Preview {
    ContentView()
}
