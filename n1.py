import tkinter as tk

root = tk.Tk()
root.title("Вибір мови")
root.geometry("300x200")

language = tk.StringVar()
language.set("Українська")

def show_choice():
    label.config(text=f"Вибрана мова: {language.get()}")


radio1 = tk.Radiobutton(root, text="Українська", variable=language, value="Українська", command=show_choice)
radio2 = tk.Radiobutton(root, text="English", variable=language, value="English", command=show_choice)
radio3 = tk.Radiobutton(root, text="Русский", variable=language, value="Русский", command=show_choice)


radio1.pack(anchor="w", padx=20, pady=5)
radio2.pack(anchor="w", padx=20, pady=5)
radio3.pack(anchor="w", padx=20, pady=5)

label = tk.Label(root, text="Вибрана мова: Українська")
label.pack(pady=20)


root.mainloop()