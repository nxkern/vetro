const button = document.getElementById("btn");
const spanText = document.getElementById("spanText");

button.addEventListener("click", () => {
    spanText.classList.toggle("no-hidden");
})
