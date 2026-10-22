//
//  OnboardingCameraRenderTests.swift
//  ThawabForGodTests
//

import CoreGraphics
import SwiftUI
import Testing
@testable import ThawabForGod

/// Renders the camera and reads pixels back, for the one property the math alone cannot promise:
/// that a rectangle on the left of a screenshot is still framed on the left in Arabic.
///
/// SwiftUI mirrors `offset(x:)` under right-to-left (O1.4), so without the camera pinning its
/// direction an Arabic screen would be framed on the mirror image of every rectangle.
@MainActor
struct OnboardingCameraRenderTests {

    private let size = CGSize(width: 200, height: 100)

    /// A two-pixel picture: red on the left, blue on the right. An `Image` because a screenshot is
    /// one, and images — unlike stacks — do not mirror.
    private func halvesImage() throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: 2, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
        context.fill(CGRect(x: 1, y: 0, width: 1, height: 1))
        return try #require(context.makeImage())
    }

    /// The colour at `x` across the middle row, as (red, blue) in 0...255.
    private func colour(of view: some View, at x: Int) throws -> (red: UInt8, blue: UInt8) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        let converted = try #require(CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        converted.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let data = try #require(converted.data).assumingMemoryBound(to: UInt8.self)
        let offset = (image.height / 2) * image.width * 4 + x * 4
        return (data[offset], data[offset + 2])
    }

    private func framed(_ shot: OnboardingCameraShot, direction: LayoutDirection) throws -> some View {
        Image(decorative: try halvesImage(), scale: 1)
            .resizable()
            .interpolation(.none)
            .frame(width: size.width, height: size.height)
            .onboardingCamera(shot, maxScale: 3, animation: .default)
            .clipped()
            .environment(\.layoutDirection, direction)
    }

    @Test(arguments: [LayoutDirection.leftToRight, .rightToLeft])
    func theLeftHalfIsFramedOnTheLeftInEitherDirection(direction: LayoutDirection) throws {
        // The middle of the left half: half the width and half the height, so the camera fits it
        // at scale 2 and the whole frame should be red, edge to edge.
        let leftHalf = OnboardingCameraShot(rect: UnitRect(x: 0, y: 0.25, w: 0.5, h: 0.5), padding: 0, spotlight: false)
        let view = try framed(leftHalf, direction: direction)

        let nearLeft = try colour(of: view, at: 20)
        let nearRight = try colour(of: view, at: 180)
        #expect(nearLeft.red > 200 && nearLeft.blue < 50, "\(direction)")
        #expect(nearRight.red > 200 && nearRight.blue < 50, "\(direction)")
    }

    @Test(arguments: [LayoutDirection.leftToRight, .rightToLeft])
    func theWholeScreenIsLeftAlone(direction: LayoutDirection) throws {
        let view = try framed(.whole, direction: direction)
        #expect(try colour(of: view, at: 20).red > 200, "\(direction)")
        #expect(try colour(of: view, at: 180).blue > 200, "\(direction)")
    }
}
