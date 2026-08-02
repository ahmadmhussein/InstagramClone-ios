//
//  CommentsViewController.swift
//  InstagramClone
//
//  Created by Ahmad on 05/07/2026.
//

import UIKit
import FirebaseFirestore
import FirebaseAuth
import InputBarAccessoryView

class CommentsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, InputBarAccessoryViewDelegate {

    @IBOutlet weak var tableView: UITableView!
    
    var postID: String?
    var comments: [Comment] = []
    let db = Firestore.firestore()
    
    let commentInputBar = InputBarAccessoryView()
    
    override var inputAccessoryView: UIView? {
        return commentInputBar
    }
    
    override var canBecomeFirstResponder: Bool {
        return true
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.delegate = self
        tableView.dataSource = self
        self.title = "Comments"
        
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 80
        
        tableView.keyboardDismissMode = .interactive
        
        commentInputBar.delegate = self
        setupInputBar()
        
        fetchComments()
    }
    
    // MARK: - Setup Input Bar
    func setupInputBar() {
        commentInputBar.inputTextView.placeholder = "إضافة تعليق..."
        commentInputBar.inputTextView.backgroundColor = .systemGray6
        commentInputBar.inputTextView.layer.cornerRadius = 18
        commentInputBar.inputTextView.layer.borderWidth = 1
        commentInputBar.inputTextView.layer.borderColor = UIColor.systemGray4.cgColor
        commentInputBar.inputTextView.textContainerInset = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        
        commentInputBar.separatorLine.isHidden = true
        commentInputBar.backgroundView.backgroundColor = .systemBackground

        commentInputBar.sendButton.setTitle("نشر", for: .normal)
        commentInputBar.sendButton.setTitleColor(.systemBlue, for: .normal)
        commentInputBar.sendButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 16)
        commentInputBar.sendButton.setSize(CGSize(width: 50, height: 40), animated: false)
    }
    
    // MARK: - Firebase Fetching
    func fetchComments() {
        guard let postID = postID else { return }
        
        db.collection("posts").document(postID).collection("comments")
            .order(by: "timestamp", descending: false)
            .addSnapshotListener { [weak self] snapshot, error in
                if let error = error {
                    print(error.localizedDescription)
                    return
                }
                
                guard let documents = snapshot?.documents else { return }
                
                self?.comments = documents.compactMap { doc -> Comment? in
                    let data = doc.data()
                    let username = data["username"] as? String ?? "مستخدم"
                    let userImage = data["userImage"] as? String ?? ""
                    let text = data["text"] as? String ?? ""
                    let timestamp = data["timestamp"] as? Double ?? 0.0
                    
                    return Comment(username: username, userImage: userImage, text: text, timestamp: timestamp)
                }
                
                DispatchQueue.main.async {
                    self?.tableView.reloadData()
                    if let count = self?.comments.count, count > 0 {
                        let indexPath = IndexPath(row: count - 1, section: 0)
                        self?.tableView.scrollToRow(at: indexPath, at: .bottom, animated: true)
                    }
                }
            }
    }
    
    // MARK: - TableView Methods
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return comments.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "CommentCell", for: indexPath) as! CommentTableViewCell
        let comment = comments[indexPath.row]
        cell.configure(with: comment)
        return cell
    }
    
    // MARK: - InputBarAccessoryViewDelegate
    func inputBar(_ inputBar: InputBarAccessoryView, didPressSendButtonWith text: String) {
        guard !text.isEmpty,
              let postID = postID,
              let currentUID = Auth.auth().currentUser?.uid else { return }
        
        inputBar.inputTextView.text = ""
        
        db.collection("users").document(currentUID).getDocument { [weak self] snapshot, error in
            guard let data = snapshot?.data(),
                  let username = data["name"] as? String else { return }
            
            let userImage = data["profileImageUrl"] as? String ?? ""
            
            let commentData: [String: Any] = [
                "username": username,
                "userImage": userImage,
                "text": text,
                "timestamp": Date().timeIntervalSince1970
            ]
            
            self?.db.collection("posts").document(postID).collection("comments").addDocument(data: commentData)
        }
    }
}

// MARK: - Custom Cell
class CommentTableViewCell: UITableViewCell {
    
    @IBOutlet weak var userImageView: UIImageView!
    @IBOutlet weak var usernameLabel: UILabel!
    @IBOutlet weak var commentLabel: UILabel!
    
    private var dataTask: URLSessionDataTask?
    
    override func awakeFromNib() {
        super.awakeFromNib()
        
        userImageView.layer.cornerRadius = 20
        userImageView.clipsToBounds = true
        
        self.backgroundColor = .systemBackground
        self.contentView.backgroundColor = .systemBackground
        usernameLabel.textColor = .label
        commentLabel.textColor = .label
        
        commentLabel.numberOfLines = 0
        
        userImageView.translatesAutoresizingMaskIntoConstraints = false
        usernameLabel.translatesAutoresizingMaskIntoConstraints = false
        commentLabel.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            userImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
            userImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            userImageView.widthAnchor.constraint(equalToConstant: 40),
            userImageView.heightAnchor.constraint(equalToConstant: 40),
            
            usernameLabel.leadingAnchor.constraint(equalTo: userImageView.trailingAnchor, constant: 10),
            usernameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            usernameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -10),
            
            commentLabel.leadingAnchor.constraint(equalTo: userImageView.trailingAnchor, constant: 10),
            commentLabel.topAnchor.constraint(equalTo: usernameLabel.bottomAnchor, constant: 5),
            commentLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -10),
            commentLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10)
        ])
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        dataTask?.cancel()
        userImageView.image = UIImage(systemName: "person.circle.fill")
    }
    
    func configure(with comment: Comment) {
        usernameLabel.text = comment.username
        commentLabel.text = comment.text
        
        if let url = URL(string: comment.userImage), !comment.userImage.isEmpty {
            dataTask = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async {
                        self?.userImageView.image = image
                    }
                }
            }
            dataTask?.resume()
        }
    }
}
