import tkinter as tk

# створення вікна
root = tk.Tk()
root.title("Програма")
root.geometry("300x200")

# функція для кнопки
def confirm():
    text = entry.get()
    label.config(text=f"Ви ввели: {text}")

# поле вводу
entry = tk.Entry(root, width=25)
entry.pack(pady=10)

# кнопка
button = tk.Button(root, text="Підтвердити", command=confirm)
button.pack(pady=5)

# текстова мітка
label = tk.Label(root, text="Введіть текст")
label.pack(pady=10)

# запуск
root.mainloop()