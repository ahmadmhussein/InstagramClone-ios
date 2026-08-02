import UIKit
import FirebaseStorage
import FirebaseFirestore
import FirebaseAuth
import PhotosUI

class AddPostViewController: UIViewController, PHPickerViewControllerDelegate, UITextViewDelegate {

    @IBOutlet weak var postImageView: UIImageView!
    @IBOutlet weak var captionTextView: UITextView!
    @IBOutlet weak var userProfileImageView: UIImageView!
    @IBOutlet weak var userNameLabel: UILabel!
    
    private let placeholderText = "Write a caption..."
    
    private let activityIndicator: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .large)
        indicator.color = .systemBlue
        indicator.hidesWhenStopped = true
        return indicator
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupUI()
        setupImageGesture()
        setupActivityIndicator()
        fetchCurrentUserData()
        
        self.navigationItem.hidesBackButton = true
        self.tabBarController?.navigationItem.hidesBackButton = true
    }
    
    private func setupUI() {
        captionTextView.delegate = self
        captionTextView.isEditable = true
        captionTextView.isSelectable = true
        captionTextView.layer.borderWidth = 1.0
        captionTextView.layer.borderColor = UIColor.systemGray4.cgColor
        captionTextView.layer.cornerRadius = 12
        
        captionTextView.text = placeholderText
        captionTextView.textColor = .systemGray
        
        userProfileImageView.layer.cornerRadius = userProfileImageView.frame.height / 2
        userProfileImageView.clipsToBounds = true
        userProfileImageView.image = UIImage(systemName: "person.circle.fill")
    }
    
    private func setupActivityIndicator() {
        view.addSubview(activityIndicator)
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
    
    private func setupImageGesture() {
        postImageView.isUserInteractionEnabled = true
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(selectImageTapped))
        postImageView.addGestureRecognizer(tapGesture)
    }
    
    private func fetchCurrentUserData() {
        guard let userID = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        db.collection("users").document(userID).getDocument { [weak self] document, error in
            guard let self = self else { return }
            
            let currentUserEmail = Auth.auth().currentUser?.email ?? "مستخدم"
            let defaultName = Auth.auth().currentUser?.displayName ?? currentUserEmail.components(separatedBy: "@").first ?? "مستخدم"
            
            if let document = document, document.exists, let data = document.data() {
                self.userNameLabel.text = data["name"] as? String ?? defaultName
                
                if let profileUrlString = data["profileImageUrl"] as? String, let url = URL(string: profileUrlString) {
                    DispatchQueue.global().async {
                        if let data = try? Data(contentsOf: url), let img = UIImage(data: data) {
                            DispatchQueue.main.async {
                                self.userProfileImageView.image = img
                            }
                        }
                    }
                }
            } else {
                self.userNameLabel.text = defaultName
            }
        }
    }
    
    @objc private func selectImageTapped() {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }
    
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        
        guard let result = results.first else { return }
        let provider = result.itemProvider
        
        if provider.canLoadObject(ofClass: UIImage.self) {
            provider.loadObject(ofClass: UIImage.self) { [weak self] image, error in
                if let selectedImage = image as? UIImage {
                    DispatchQueue.main.async {
                        self?.postImageView.image = selectedImage
                    }
                }
            }
        }
    }
    
    func textViewDidBeginEditing(_ textView: UITextView) {
        if textView.text == placeholderText && textView.textColor == .systemGray {
            textView.text = ""
            textView.textColor = .label
        }
    }
    
    func textViewDidEndEditing(_ textView: UITextView) {
        if textView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            textView.text = placeholderText
            textView.textColor = .systemGray
        }
    }
    
    private func clearFields() {
        postImageView.image = UIImage(systemName: "photo.fill")
        captionTextView.text = placeholderText
        captionTextView.textColor = .systemGray
    }
    
    private func showSuccessAlert() {
        let alert = UIAlertController(title: "نجاح", message: "تم حفظ المنشور بنجاح!", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "موافق", style: .default, handler: { _ in
            self.dismiss(animated: true)
        }))
        present(alert, animated: true)
    }
    
    @IBAction func shareButtonTapped(_ sender: UIButton) {
        guard let image = postImageView.image,
              image != UIImage(systemName: "photo.fill"),
              let imageData = image.jpegData(compressionQuality: 0.5),
              let userID = Auth.auth().currentUser?.uid else {
            
            let alert = UIAlertController(title: "تنبيـه", message: "يرجى اختيار صورة للمنشور أولاً.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "موافق", style: .default))
            present(alert, animated: true)
            return
        }
        
        sender.isEnabled = false
        activityIndicator.startAnimating()
        
        var caption = captionTextView.text ?? ""
        if caption == placeholderText && captionTextView.textColor == .systemGray {
            caption = ""
        }
        
        let db = Firestore.firestore()
        
        db.collection("users").document(userID).getDocument { [weak self] document, error in
            guard let self = self else { return }
            
            let currentUserEmail = Auth.auth().currentUser?.email ?? "مستخدم"
            let defaultName = Auth.auth().currentUser?.displayName ?? currentUserEmail.components(separatedBy: "@").first ?? "مستخدم"
            
            var finalUsername = defaultName
            var finalUserImage = "person.circle.fill"
            
            if let document = document, document.exists, let data = document.data() {
                finalUsername = data["name"] as? String ?? defaultName
                finalUserImage = data["profileImageUrl"] as? String ?? "person.circle.fill"
            }
            
            let postID = UUID().uuidString
            let storageRef = Storage.storage().reference().child("posts_images/\(postID).jpg")
            
            storageRef.putData(imageData, metadata: nil) { metadata, error in
                if let error = error {
                    print("Error uploading image: \(error.localizedDescription)")
                    DispatchQueue.main.async {
                        sender.isEnabled = true
                        self.activityIndicator.stopAnimating()
                    }
                    return
                }
                
                storageRef.downloadURL { url, error in
                    guard let imageUrlString = url?.absoluteString else {
                        DispatchQueue.main.async {
                            sender.isEnabled = true
                            self.activityIndicator.stopAnimating()
                        }
                        return
                    }
                    
                    let postData: [String: Any] = [
                        "username": finalUsername,
                        "userImage": finalUserImage,
                        "postImage": imageUrlString,
                        "caption": caption,
                        "likesCount": 0,
                        "timestamp": FieldValue.serverTimestamp()
                    ]
                    
                    db.collection("posts").document(postID).setData(postData) { error in
                        DispatchQueue.main.async {
                            sender.isEnabled = true
                            self.activityIndicator.stopAnimating()
                            
                            if let error = error {
                                print("Error saving post: \(error.localizedDescription)")
                            } else {
                                self.clearFields()
                                self.showSuccessAlert()
                            }
                        }
                    }
                }
            }
        }
    }
}
