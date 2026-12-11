//
//  BroadcastSetupViewController.swift
//  BroadcastUploadExtensionSetupUI
//

import ReplayKit
import UIKit

class BroadcastSetupViewController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = UIColor(red: 0.055, green: 0.090, blue: 0.149, alpha: 1.0)

    let titleLabel = UILabel()
    titleLabel.text = "Kinora With Edit & Protect"
    titleLabel.font = .systemFont(ofSize: 22, weight: .semibold)
    titleLabel.textAlignment = .center
    titleLabel.numberOfLines = 2
    titleLabel.textColor = UIColor(red: 0.969, green: 0.945, blue: 0.902, alpha: 1.0)

    let messageLabel = UILabel()
    messageLabel.text =
      "Start the broadcast to capture this iPhone. Stop it from the status bar, then return to Kinora With Edit & Protect to save the clip."
    messageLabel.font = .systemFont(ofSize: 16, weight: .regular)
    messageLabel.textAlignment = .center
    messageLabel.numberOfLines = 0
    messageLabel.textColor = UIColor(red: 0.718, green: 0.753, blue: 0.808, alpha: 1.0)

    let startButton = UIButton(type: .system)
    startButton.setTitle("Start Broadcast", for: .normal)
    startButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
    startButton.backgroundColor = UIColor(red: 0.894, green: 0.761, blue: 0.478, alpha: 1.0)
    startButton.setTitleColor(UIColor(red: 0.110, green: 0.078, blue: 0.031, alpha: 1.0), for: .normal)
    startButton.layer.cornerRadius = 22
    startButton.contentEdgeInsets = UIEdgeInsets(top: 14, left: 24, bottom: 14, right: 24)
    startButton.addTarget(self, action: #selector(startTapped), for: .touchUpInside)

    let cancelButton = UIButton(type: .system)
    cancelButton.setTitle("Cancel", for: .normal)
    cancelButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .regular)
    cancelButton.setTitleColor(
      UIColor(red: 0.557, green: 0.557, blue: 0.576, alpha: 1.0),
      for: .normal
    )
    cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)

    let stack = UIStackView(arrangedSubviews: [
      titleLabel, messageLabel, startButton, cancelButton,
    ])
    stack.axis = .vertical
    stack.spacing = 16
    stack.alignment = .center
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)

    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
      stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
      stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
      startButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
    ])
  }

  @objc private func startTapped() {
    userDidFinishSetup()
  }

  @objc private func cancelTapped() {
    userDidCancelSetup()
  }

  private func userDidFinishSetup() {
    let broadcastURL = URL(string: "https://kinora.local/broadcast")!
    let setupInfo: [String: NSCoding & NSObjectProtocol] = [
      "broadcastName": "Kinora With Edit & Protect" as NSString,
    ]
    extensionContext?.completeRequest(withBroadcast: broadcastURL, setupInfo: setupInfo)
  }

  private func userDidCancelSetup() {
    let error = NSError(
      domain: "com.kinora.screenrecorder.redact",
      code: -1,
      userInfo: [NSLocalizedDescriptionKey: "Broadcast setup cancelled."]
    )
    extensionContext?.cancelRequest(withError: error)
  }
}
