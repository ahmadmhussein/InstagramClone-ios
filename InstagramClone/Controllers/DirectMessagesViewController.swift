import UIKit
import FirebaseFirestore
import FirebaseAuth

class DirectMessagesViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    
    @IBOutlet weak var tableView: UITableView!
    
    var users: [ChatUser] = []
    let db = Firestore.firestore()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.delegate = self
        tableView.dataSource = self
        fetchUsers()
    }
    
    func fetchUsers() {
        guard let currentUID = Auth.auth().currentUser?.uid else { return }
        
        db.collection("users").getDocuments { [weak self] snapshot, error in
            if let error = error {
                print(error.localizedDescription)
                return
            }
            
            guard let documents = snapshot?.documents else { return }
            
            self?.users.removeAll()
            for document in documents {
                let data = document.data()
                let uid = document.documentID
                let name = data["name"] as? String ?? "مستخدم"
                let profileImageUrl = data["profileImageUrl"] as? String ?? "" // سحب رابط الصورة
                
                if uid != currentUID {
                    // تمرير الرابط للموديل
                    self?.users.append(ChatUser(uid: uid, name: name, profileImageUrl: profileImageUrl))
                }
            }
            
            DispatchQueue.main.async {
                self?.tableView.reloadData()
            }
        }
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return users.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "InboxCell", for: indexPath) as! InboxTableViewCell
        let user = users[indexPath.row]
        
        // استخدمنا دالة Configure للترتيب وتحميل الصورة
        cell.configure(with: user)
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 85
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let selectedUser = users[indexPath.row]
        performSegue(withIdentifier: "goToChat", sender: selectedUser)
        tableView.deselectRow(at: indexPath, animated: true)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "goToChat" {
            if let chatVC = segue.destination as? ChatRoomViewController,
               let selectedUser = sender as? ChatUser {
                chatVC.title = selectedUser.name
                chatVC.receiverID = selectedUser.uid
            }
        }
    }
}

class InboxTableViewCell: UITableViewCell {
    @IBOutlet weak var userImageView: UIImageView!
    @IBOutlet weak var userNameLabel: UILabel!
    @IBOutlet weak var lastMessageLabel: UILabel!
    
    private var imageDataTask: URLSessionDataTask? // عشان نلغي التحميل لو عملت سكرول سريع

    override func awakeFromNib() {
        super.awakeFromNib()
        userImageView.layer.cornerRadius = userImageView.frame.height / 2
        userImageView.clipsToBounds = true
        self.selectionStyle = .none // ضفتها لك عشان الخلية ما يصير لونها رمادي لما تضغط عليها
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        imageDataTask?.cancel() // إلغاء الصورة القديمة
        userImageView.image = UIImage(systemName: "person.circle.fill")
        userImageView.tintColor = .gray
    }
    
    func configure(with user: ChatUser) {
        userNameLabel.text = user.name
        lastMessageLabel.text = "اضغط لبدء المحادثة..."
        
        // تحميل الصورة من الرابط
        if let urlString = user.profileImageUrl, !urlString.isEmpty, let url = URL(string: urlString) {
            imageDataTask = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async {
                        self?.userImageView.image = image
                    }
                }
            }
            imageDataTask?.resume()
        } else {
            // الصورة الافتراضية إذا الحساب ما عنده صورة
            userImageView.image = UIImage(systemName: "person.circle.fill")
            userImageView.tintColor = .gray
        }
    }
}
