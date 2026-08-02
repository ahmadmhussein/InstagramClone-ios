import UIKit
import FirebaseFirestore
import FirebaseAuth

class OtherUserProfileViewController: UIViewController, UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    
    @IBOutlet weak var profileImageView: UIImageView!
    @IBOutlet weak var nameLabel: UILabel!
    @IBOutlet weak var bioLabel: UILabel!
    @IBOutlet weak var postsCountLabel: UILabel!
    
    @IBOutlet weak var followersCountLabel: UILabel!
    @IBOutlet weak var followingCountLabel: UILabel!
    
    @IBOutlet weak var followButton: UIButton!
    @IBOutlet weak var messageButton: UIButton!
    @IBOutlet weak var collectionView: UICollectionView!
    
    var user: ChatUser?
    var userPosts: [Post] = []
    
    var isFollowing = false
    var followersCount = 0
    
    let db = Firestore.firestore()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        profileImageView.layer.cornerRadius = profileImageView.frame.height / 2
        profileImageView.clipsToBounds = true
        
        followButton.layer.cornerRadius = 8
        messageButton.layer.cornerRadius = 8
        
        collectionView.delegate = self
        collectionView.dataSource = self
        
        setupUserData()
        fetchUserDataAndPosts()
        checkIfFollowing()
    }
    
    func setupUserData() {
        guard let user = user else { return }
        nameLabel.text = user.name
        bioLabel.text = ""
        postsCountLabel.text = "0"
        followersCountLabel?.text = "0"
        followingCountLabel?.text = "0"
    }
    
    private func fetchUserDataAndPosts() {
        guard let user = user, let currentUID = Auth.auth().currentUser?.uid else { return }
        
        db.collection("users").document(user.uid).getDocument { [weak self] document, error in
            guard let self = self else { return }
            
            if let document = document, document.exists, let data = document.data() {
                if let bio = data["bio"] as? String {
                    self.bioLabel.text = bio
                }
                
                let followersArray = data["followers"] as? [String] ?? []
                let followingArray = data["following"] as? [String] ?? []
                
                self.followersCount = followersArray.count
                
                DispatchQueue.main.async {
                    self.followersCountLabel?.text = "\(self.followersCount)"
                    self.followingCountLabel?.text = "\(followingArray.count)"
                }
                
                if let profileImageUrlString = data["profileImageUrl"] as? String, let url = URL(string: profileImageUrlString) {
                    URLSession.shared.dataTask(with: url) { data, response, error in
                        if let data = data, let image = UIImage(data: data) {
                            DispatchQueue.main.async { self.profileImageView.image = image }
                        }
                    }.resume()
                } else {
                    self.profileImageView.image = UIImage(systemName: "person.circle.fill")
                }
            }
        }
        
        db.collection("posts")
            .whereField("username", isEqualTo: user.name)
            .getDocuments { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print(error.localizedDescription)
                    return
                }
                
                guard let documents = snapshot?.documents else { return }
                
                self.userPosts = documents.compactMap { doc -> Post? in
                    let data = doc.data()
                    let docId = doc.documentID
                    
                    let username = data["username"] as? String ?? "مستخدم"
                    let userImage = data["userImage"] as? String ?? "person.circle.fill"
                    let postImage = data["postImage"] as? String ?? ""
                    let caption = data["caption"] as? String ?? ""
                    let likesCountInt = data["likesCount"] as? Int ?? 0
                    
                    let likedBy = data["likedBy"] as? [String] ?? []
                    let isLiked = likedBy.contains(currentUID)
                    
                    let timestamp = data["timestamp"] as? Timestamp
                    let date = timestamp?.dateValue() ?? Date()
                    let formatter = RelativeDateTimeFormatter()
                    formatter.unitsStyle = .full
                    let timeAgoString = formatter.localizedString(for: date, relativeTo: Date())
                    
                    return Post(id: docId, username: username, userImage: userImage, postImage: postImage, likesCount: "\(likesCountInt)", caption: caption, timeAgo: timeAgoString, isLiked: isLiked)
                }
                
                DispatchQueue.main.async {
                    self.postsCountLabel.text = "\(self.userPosts.count)"
                    self.collectionView.reloadData()
                }
            }
    }
    
    private func checkIfFollowing() {
        guard let targetUserID = user?.uid,
              let currentUserID = Auth.auth().currentUser?.uid else { return }
        
        db.collection("users").document(targetUserID).getDocument { [weak self] document, error in
            if let document = document, document.exists {
                let followers = document.data()?["followers"] as? [String] ?? []
                self?.isFollowing = followers.contains(currentUserID)
                
                DispatchQueue.main.async {
                    self?.updateFollowButtonUI()
                }
            }
        }
    }
    
    private func updateFollowButtonUI() {
        if isFollowing {
            followButton.setTitle("Unfollow", for: .normal)
            followButton.backgroundColor = .systemGray5
            followButton.setTitleColor(.black, for: .normal)
        } else {
            followButton.setTitle("Follow", for: .normal)
            followButton.backgroundColor = .systemBlue
            followButton.setTitleColor(.white, for: .normal)
        }
    }
    
    @IBAction func followButtonTapped(_ sender: UIButton) {
        guard let targetUserID = user?.uid,
              let currentUserID = Auth.auth().currentUser?.uid else { return }
        
        isFollowing.toggle()
        updateFollowButtonUI()
        
        if isFollowing {
            followersCount += 1
        } else {
            followersCount -= 1
        }
        followersCountLabel?.text = "\(followersCount)"
        
        let targetUserRef = db.collection("users").document(targetUserID)
        let currentUserRef = db.collection("users").document(currentUserID)
        
        if isFollowing {
            targetUserRef.updateData(["followers": FieldValue.arrayUnion([currentUserID])])
            currentUserRef.updateData(["following": FieldValue.arrayUnion([targetUserID])])
        } else {
            targetUserRef.updateData(["followers": FieldValue.arrayRemove([currentUserID])])
            currentUserRef.updateData(["following": FieldValue.arrayRemove([targetUserID])])
        }
    }
    
    @IBAction func messageButtonTapped(_ sender: UIButton) {
        performSegue(withIdentifier: "goToChatFromProfile", sender: user)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "goToChatFromProfile" {
            if let chatVC = segue.destination as? ChatRoomViewController,
               let selectedUser = sender as? ChatUser {
                chatVC.title = selectedUser.name
                chatVC.receiverID = selectedUser.uid
            }
        } else if segue.identifier == "goToPostDetail" {
            if let destVC = segue.destination as? PostDetailViewController,
               let post = sender as? Post {
                destVC.post = post
            }
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return userPosts.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "OtherUserPostCell", for: indexPath) as! OtherUserPostCell
        if !userPosts.isEmpty {
            cell.configure(with: userPosts[indexPath.item].postImage)
        }
        return cell
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let selectedPost = userPosts[indexPath.item]
        performSegue(withIdentifier: "goToPostDetail", sender: selectedPost)
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let size = (collectionView.frame.width - 4) / 3
        return CGSize(width: size, height: size)
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
        return 2
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
        return 2
    }
}

class OtherUserPostCell: UICollectionViewCell {
    
    @IBOutlet weak var postImageView: UIImageView!
    
    func configure(with urlString: String) {
        postImageView.contentMode = .scaleAspectFill
        postImageView.clipsToBounds = true
        
        if let url = URL(string: urlString) {
            URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async { self?.postImageView.image = image }
                }
            }.resume()
        } else {
            postImageView.image = UIImage(systemName: "photo")
        }
    }
}
